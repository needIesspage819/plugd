import SwiftUI
import AVFoundation
import Photos
import ImageIO
import UniformTypeIdentifiers

/// Turns a live screen into a Live Photo (for an animated Lock Screen) or a plain video.
@MainActor
enum LiveExporter {
    enum Kind { case livePhoto, video }

    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Renders frames, writes a .mov (and a still for Live Photos) and saves to Photos.
    static func export(_ scene: LiveScene, theme: PlugdTheme, kind: Kind, seconds: Double = 3, object: Bool = false,
                       depth: Bool = false, progress: @escaping (Double) -> Void) async throws {
        let lifted = depth ? await DepthLift.prepare(theme) : false
        try await exportFrames(kind: kind, seconds: seconds, progress: progress) { t in
            AnyView(LiveFrame(scene: scene, theme: theme, t: 1000 + t, object: object, depth: lifted))
        }
    }

    /// Same, for any view drawn at time t (seconds from 0). Loops cleanly when the view repeats every `seconds`.
    static func exportFrames(kind: Kind, seconds: Double = 3, progress: @escaping (Double) -> Void,
                             frame: (Double) -> AnyView) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw Failure(message: "Plugd needs permission to add to Photos.") }

        let points = WallpaperMaker.screenSize
        let scale: CGFloat = 2.5
        let pw = Int(points.width * scale) / 2 * 2, ph = Int(points.height * scale) / 2 * 2
        let fps = 30
        let frames = Int(seconds * Double(fps))
        let id = UUID().uuidString
        let dir = FileManager.default.temporaryDirectory
        let movURL = dir.appendingPathComponent("plugd-live-\(id).mov")
        let jpgURL = dir.appendingPathComponent("plugd-live-\(id).jpg")
        try? FileManager.default.removeItem(at: movURL)
        // Temp files go whether the save works or throws.
        defer {
            try? FileManager.default.removeItem(at: movURL)
            try? FileManager.default.removeItem(at: jpgURL)
        }

        let writer = try AVAssetWriter(outputURL: movURL, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: pw, AVVideoHeightKey: ph,
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: pw, kCVPixelBufferHeightKey as String: ph,
        ])
        writer.add(input)

        var metaAdaptor: AVAssetWriterInputMetadataAdaptor?
        if kind == .livePhoto {
            let item = AVMutableMetadataItem()
            item.keySpace = .quickTimeMetadata
            item.key = "com.apple.quicktime.content.identifier" as NSString
            item.value = id as NSString
            item.dataType = "com.apple.metadata.datatype.UTF-8"
            writer.metadata = [item]

            let spec: NSDictionary = [
                kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier: "mdta/com.apple.quicktime.still-image-time",
                kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType: "com.apple.metadata.datatype.int8",
            ]
            var desc: CMFormatDescription?
            CMMetadataFormatDescriptionCreateWithMetadataSpecifications(allocator: kCFAllocatorDefault, metadataType: kCMMetadataFormatType_Boxed,
                                                                        metadataSpecifications: [spec] as CFArray, formatDescriptionOut: &desc)
            let metaInput = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: desc)
            writer.add(metaInput)
            metaAdaptor = AVAssetWriterInputMetadataAdaptor(assetWriterInput: metaInput)
        }

        guard writer.startWriting() else { throw Failure(message: writer.error?.localizedDescription ?? "Could not start the video.") }
        writer.startSession(atSourceTime: .zero)

        if let metaAdaptor {
            let still = AVMutableMetadataItem()
            still.keySpace = .quickTimeMetadata
            still.key = "com.apple.quicktime.still-image-time" as NSString
            still.value = 0 as NSNumber
            still.dataType = "com.apple.metadata.datatype.int8"
            let mid = CMTime(value: CMTimeValue(frames / 2), timescale: CMTimeScale(fps))
            metaAdaptor.append(AVTimedMetadataGroup(items: [still], timeRange: CMTimeRange(start: mid, duration: CMTime(value: 1, timescale: 100))))
        }

        var stillImage: CGImage?
        var lastFrame: CGImage?
        for f in 0..<frames {
            let t = Double(f) / Double(fps)
            let view = frame(t).frame(width: points.width, height: points.height)
            let r = ImageRenderer(content: view)
            r.scale = scale
            // A frame that fails to render repeats the last one, so the video doesn't skip and the still exists.
            guard let cg = r.cgImage ?? lastFrame else { continue }
            lastFrame = cg
            if f == frames / 2 { stillImage = cg }
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 5_000_000) }
            if let pool = adaptor.pixelBufferPool, let buf = makeBuffer(pool: pool, image: cg, w: pw, h: ph) {
                adaptor.append(buf, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: CMTimeScale(fps)))
            }
            progress(Double(f + 1) / Double(frames))
            await Task.yield()
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw Failure(message: writer.error?.localizedDescription ?? "Video failed.") }

        if kind == .livePhoto {
            guard let stillImage, let dest = CGImageDestinationCreateWithURL(jpgURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
                throw Failure(message: "Could not make the still photo.")
            }
            let props: [CFString: Any] = [kCGImagePropertyMakerAppleDictionary: ["17": id], kCGImageDestinationLossyCompressionQuality: 0.9]
            CGImageDestinationAddImage(dest, stillImage, props as CFDictionary)
            CGImageDestinationFinalize(dest)
        }

        try await PHPhotoLibrary.shared().performChanges {
            let req = PHAssetCreationRequest.forAsset()
            if kind == .livePhoto {
                req.addResource(with: .photo, fileURL: jpgURL, options: nil)
                req.addResource(with: .pairedVideo, fileURL: movURL, options: nil)
            } else {
                req.addResource(with: .video, fileURL: movURL, options: nil)
            }
        }
    }

    private static func makeBuffer(pool: CVPixelBufferPool, image: CGImage, w: Int, h: Int) -> CVPixelBuffer? {
        var out: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &out)
        guard let buf = out else { return nil }
        CVPixelBufferLockBaseAddress(buf, [])
        defer { CVPixelBufferUnlockBaseAddress(buf, []) }
        guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return buf
    }
}
