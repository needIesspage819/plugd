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

        // 1080 wide in the phone's own screen shape (e.g. 1080x2340), so the Lock Screen shows it uncropped.
        let points = WallpaperMaker.screenSize
        let scale: CGFloat = 1080 / points.width
        let pw = 1080, ph = Int((points.height * scale).rounded()) / 2 * 2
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
        defer { if writer.status == .writing { writer.cancelWriting() } }
        func checkWriter() throws {
            guard writer.status == .writing else {
                throw Failure(message: writer.error?.localizedDescription ?? "The video writer stopped.")
            }
        }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: pw, AVVideoHeightKey: ph,
            // Plenty of bits so fine snow and sparks don't smear; Rec. 709 tags so colors match the in-app preview.
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000, AVVideoExpectedSourceFrameRateKey: fps,
                                              AVVideoMaxKeyFrameIntervalKey: fps] as [String: Any],
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                                        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: pw, kCVPixelBufferHeightKey as String: ph,
        ])
        guard writer.canAdd(input) else { throw Failure(message: "Couldn't add a video track.") }
        writer.add(input)

        var metaAdaptor: AVAssetWriterInputMetadataAdaptor?
        if kind == .livePhoto {
            func meta(_ key: String, _ value: NSCopying & NSObjectProtocol, _ type: String) -> AVMetadataItem {
                let item = AVMutableMetadataItem()
                item.keySpace = .quickTimeMetadata
                item.key = key as NSString
                item.value = value
                item.dataType = "com.apple.metadata.datatype." + type
                return item
            }
            // The identifier pairs the video with the still. The other three are what the Camera writes on its own
            // Live Photos; the Lock Screen looks at them before it offers motion.
            writer.metadata = [
                meta("com.apple.quicktime.content.identifier", id as NSString, "UTF-8"),
                meta("com.apple.quicktime.live-photo.auto", NSNumber(value: Int8(1)), "int8"),
                meta("com.apple.quicktime.live-photo.vitality-score", NSNumber(value: Float(1)), "float32"),
                meta("com.apple.quicktime.live-photo.vitality-scoring-version", NSNumber(value: Int64(4)), "int64"),
            ]

            let spec: NSDictionary = [
                kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier: "mdta/com.apple.quicktime.still-image-time",
                kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType: "com.apple.metadata.datatype.int8",
            ]
            var desc: CMFormatDescription?
            let status = CMMetadataFormatDescriptionCreateWithMetadataSpecifications(
                allocator: kCFAllocatorDefault, metadataType: kCMMetadataFormatType_Boxed,
                metadataSpecifications: [spec] as CFArray, formatDescriptionOut: &desc
            )
            guard status == 0, let desc else { throw Failure(message: "Couldn't make the Live Photo metadata.") }
            let metaInput = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: desc)
            metaInput.expectsMediaDataInRealTime = false
            guard writer.canAdd(metaInput) else { throw Failure(message: "Couldn't add the Live Photo metadata.") }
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
            try await LiveWriteWait.ready(isReady: { metaAdaptor.assetWriterInput.isReadyForMoreMediaData }, checkWriter: checkWriter)
            let moment = CMTimeRange(start: mid, duration: CMTime(value: 1, timescale: CMTimeScale(fps)))
            guard metaAdaptor.append(AVTimedMetadataGroup(items: [still], timeRange: moment)) else {
                throw Failure(message: writer.error?.localizedDescription ?? "Couldn't write the Live Photo metadata.")
            }
            // Its only sample is in. Leaving it open makes the writer wait on it and the video stalls.
            metaAdaptor.assetWriterInput.markAsFinished()
        }

        var stillImage: CGImage?
        var lastFrame: CGImage?
        for f in 0..<frames {
            let t = Double(f) / Double(fps)
            let view = frame(t).frame(width: points.width, height: points.height)
            let r = ImageRenderer(content: view)
            r.scale = scale
            // A frame that fails to render repeats the last one, so the video doesn't skip and the still exists.
            guard let cg = r.cgImage ?? lastFrame else { throw Failure(message: "Couldn't draw the first video frame.") }
            lastFrame = cg
            if f == frames / 2 { stillImage = cg }
            try await LiveWriteWait.ready(isReady: { input.isReadyForMoreMediaData }, checkWriter: checkWriter)
            guard let pool = adaptor.pixelBufferPool, let buf = makeBuffer(pool: pool, image: cg, w: pw, h: ph) else {
                throw Failure(message: "Couldn't prepare the next video frame.")
            }
            let time = CMTime(value: CMTimeValue(f), timescale: CMTimeScale(fps))
            guard adaptor.append(buf, withPresentationTime: time) else {
                throw Failure(message: writer.error?.localizedDescription ?? "Couldn't write the next video frame.")
            }
            progress(Double(f + 1) / Double(frames))
            await Task.yield()
        }
        input.markAsFinished()
        // Exactly `seconds` long (the last frame gets its full 1/30 s).
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(frames), timescale: CMTimeScale(fps)))
        await writer.finishWriting()
        guard writer.status == .completed else { throw Failure(message: writer.error?.localizedDescription ?? "Video failed.") }

        if kind == .livePhoto {
            guard let stillImage, let dest = CGImageDestinationCreateWithURL(jpgURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
                throw Failure(message: "Could not make the still photo.")
            }
            let props: [CFString: Any] = [kCGImagePropertyMakerAppleDictionary: ["17": id], kCGImageDestinationLossyCompressionQuality: 0.9]
            CGImageDestinationAddImage(dest, stillImage, props as CFDictionary)
            guard CGImageDestinationFinalize(dest) else { throw Failure(message: "Couldn't write the Live Photo's still image.") }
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
