// A PNG alone can be SpringBoard, a splash screen, or an unrendered app view.
import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import Vision

func fail(_ reason: String) -> Never {
    FileHandle.standardError.write(Data((reason + "\n").utf8))
    exit(1)
}

let args = CommandLine.arguments
guard args.count >= 4, ["art", "text"].contains(args[2]) else {
    fail("Usage: check-frame PNG art|text REQUIRED_TEXT...")
}
let url = URL(fileURLWithPath: args[1])
guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
      image.width >= 1080, image.height >= 2340, image.height > image.width else {
    fail("Expected a full portrait screenshot from the 12 mini.")
}
print("\(image.width)×\(image.height) px")

let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.recognitionLanguages = ["en-US"]
try VNImageRequestHandler(cgImage: image).perform([request])
let recognized = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " | ")
print("Visible text: \(recognized)")
func normalized(_ s: String) -> String {
    s.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
}
for phrase in args.dropFirst(3) where !normalized(recognized).contains(normalized(phrase)) {
    fail("Missing foreground text: \(phrase)")
}

if args[2] == "art" {
    // Left of the phone mock and above the title/CTA; text or status bars cannot
    // make an otherwise flat Home artwork region pass.
    let w = CGFloat(image.width), h = CGFloat(image.height)
    let rect = CGRect(x: w * 0.08, y: h * 0.20, width: w * 0.28, height: h * 0.22).integral
    guard let crop = image.cropping(to: rect) else { fail("Missing Home artwork region.") }
    let n = 32
    var pixels = [UInt8](repeating: 0, count: n * n * 4)
    let rendered = pixels.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) -> Bool in
        guard let context = CGContext(data: buffer.baseAddress, width: n, height: n, bitsPerComponent: 8,
                                      bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        context.interpolationQuality = .medium
        context.draw(crop, in: CGRect(x: 0, y: 0, width: CGFloat(n), height: CGFloat(n)))
        return true
    }
    guard rendered else { fail("Could not decode Home artwork pixels.") }
    // Trim the edges of the distribution; a few stray pixels can't count as art.
    let spread = (0..<3).map { channel in
        let values = stride(from: channel, to: pixels.count, by: 4).map { pixels[$0] }.sorted()
        return Int(values[values.count * 9 / 10]) - Int(values[values.count / 10])
    }.max() ?? 0
    print("Home artwork color spread: \(spread)")
    guard spread >= 8 else { fail("Home artwork is blank or nearly flat.") }
    let digest = SHA256.hash(data: Data(pixels)).map { String(format: "%02x", Int($0)) }.joined()
    print("art-sha256=\(digest)")
}
