import SwiftUI
import UIKit
import ImageIO

/// Stores the photos behind photo themes, small and cached, so previews stay fast.
enum PhotoBank {
    /// Decoded bitmaps, limited by bytes (a 720x1560 photo is ~4.5 MB once decoded).
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = StockArt.inWidget ? 4 : 64
        c.totalCostLimit = (StockArt.inWidget ? 12 : 96) * 1_048_576
        return c
    }()

    static func cost(_ i: UIImage) -> Int { i.cgImage.map { $0.bytesPerRow * $0.height } ?? 0 }

    /// The old place: this process's own Documents (widgets can't see the app's).
    private static let legacyFolder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("PhotoThemes", isDirectory: true)

    /// App Group folder when the build has one (widgets see photo themes), else the old Documents folder.
    static let folder: URL = {
        let fm = FileManager.default
        let u = SharedStore.container?.appendingPathComponent("PhotoThemes", isDirectory: true) ?? PhotoBank.legacyFolder
        try? fm.createDirectory(at: u, withIntermediateDirectories: true)
        // Copy (not move) older photos in, so a later install without the group still finds them.
        if u != PhotoBank.legacyFolder, let old = try? fm.contentsOfDirectory(atPath: PhotoBank.legacyFolder.path) {
            for n in old where !fm.fileExists(atPath: u.appendingPathComponent(n).path) {
                try? fm.copyItem(at: PhotoBank.legacyFolder.appendingPathComponent(n), to: u.appendingPathComponent(n))
            }
        }
        return u
    }()

    static func url(_ name: String) -> URL? {
        name.hasPrefix("b:") ? StockArt.photoURL(String(name.dropFirst(2))) : folder.appendingPathComponent(name)
    }

    /// Full-size photo, decoded once up front (not lazily on the first draw) and kept in the cache.
    static func image(_ name: String) -> UIImage? {
        if let i = cache.object(forKey: name as NSString) { return i }
        guard let u = url(name), let i = decode(u) else { return nil }
        cache.setObject(i, forKey: name as NSString, cost: cost(i))
        return i
    }

    /// The photo decoded no bigger than `maxPixel` on its longest side, for tiles and thumbnails.
    /// Sizes snap to 256 px steps so a grid shares a few cache entries; the full copy is reused when it's already in memory.
    static func image(_ name: String, maxPixel: CGFloat) -> UIImage? {
        if let full = cache.object(forKey: name as NSString) { return full }
        // SwiftUI can propose non-finite geometry during initial layout. Bound the size
        // before converting it to an integer cache key or asking ImageIO to decode it.
        let target = maxPixel.isFinite ? min(4096, max(256, maxPixel)) : 256
        let side = (target / 256).rounded(.up) * 256
        let key = "\(name)@\(Int(side))" as NSString
        if let i = cache.object(forKey: key) { return i }
        guard let u = url(name), let i = decode(u, maxPixel: side) else { return nil }
        cache.setObject(i, forKey: key, cost: cost(i))
        return i
    }

    /// Drops a photo and its sized copies from memory.
    private static func forget(_ name: String) {
        cache.removeObject(forKey: name as NSString)
        for k in 1...16 { cache.removeObject(forKey: "\(name)@\(k * 256)" as NSString) }
    }

    /// ImageIO decode straight to the target size, orientation applied. Never upscales.
    static func decode(_ url: URL, maxPixel: CGFloat = 4096) -> UIImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceShouldCacheImmediately: true,
                                     kCGImageSourceThumbnailMaxPixelSize: maxPixel]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// Shrinks to phone size and saves as JPEG. Returns the file name.
    static func save(_ img: UIImage, name: String) -> String? {
        let small = downscale(img, maxSide: 1600)
        guard let data = small.jpegData(compressionQuality: 0.82) else { return nil }
        do {
            try data.write(to: folder.appendingPathComponent(name), options: .atomic)
            forget(name)
            cache.setObject(small, forKey: name as NSString, cost: cost(small))
            return name
        } catch { return nil }
    }

    /// Saves a see-through image (a lifted object) as PNG. Returns the file name.
    static func savePNG(_ img: UIImage, name: String) -> String? {
        guard let data = downscale(img, maxSide: 1200).pngData() else { return nil }
        do { try data.write(to: folder.appendingPathComponent(name), options: .atomic); return name } catch { return nil }
    }

    static func delete(_ names: [String]) {
        for n in names {
            forget(n)
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(n))
            try? FileManager.default.removeItem(at: legacyFolder.appendingPathComponent(n))
        }
    }

    /// Decodes straight to a small size (orientation applied), never the full camera bitmap.
    static func thumbnail(_ data: Data, maxSide: CGFloat) -> UIImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceShouldCacheImmediately: true,
                                     kCGImageSourceThumbnailMaxPixelSize: maxSide]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    static func downscale(_ img: UIImage, maxSide: CGFloat) -> UIImage {
        let s = img.size
        let k = min(1, maxSide / max(s.width, s.height, 1))
        let target = CGSize(width: (s.width * k).rounded(), height: (s.height * k).rounded())
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: target, format: f).image { _ in img.draw(in: CGRect(origin: .zero, size: target)) }
    }

    /// Theme colors pulled from photos: base, mid, glow, pop, plus an accent.
    static func palette(from images: [UIImage]) -> (palette: [String], accent: String) {
        var px: [(h: CGFloat, s: CGFloat, b: CGFloat)] = []
        for img in images.prefix(6) {
            guard let cg = img.cgImage else { continue }
            let n = 8
            var raw = [UInt8](repeating: 0, count: n * n * 4)
            guard let ctx = CGContext(data: &raw, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
            for i in stride(from: 0, to: raw.count, by: 4) {
                var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                UIColor(red: CGFloat(raw[i]) / 255, green: CGFloat(raw[i + 1]) / 255, blue: CGFloat(raw[i + 2]) / 255, alpha: 1)
                    .getHue(&h, saturation: &s, brightness: &b, alpha: &a)
                px.append((h, s, b))
            }
        }
        guard !px.isEmpty else { return (["0E0E14", "23233A", "7A5CFF", "FF5C8A"], "FF5C8A") }
        let dark = px.min { $0.b < $1.b }!
        let vivid = px.sorted { $0.s * $0.b > $1.s * $1.b }
        let glow = vivid[0]
        // Pop: the most vivid color whose hue is far from glow.
        let pop = vivid.first { hueGap($0.h, glow.h) > 0.18 && $0.s > 0.25 } ?? (h: (glow.h + 0.5).truncatingRemainder(dividingBy: 1), s: 0.7, b: 1)
        func hex(_ h: CGFloat, _ s: CGFloat, _ b: CGFloat) -> String {
            var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0, a: CGFloat = 0
            UIColor(hue: h, saturation: min(1, s), brightness: min(1, b), alpha: 1).getRed(&r, green: &g, blue: &bl, alpha: &a)
            return String(format: "%02X%02X%02X", Int(r * 255), Int(g * 255), Int(bl * 255))
        }
        let base = hex(dark.h, min(0.6, dark.s), 0.09)
        let mid = hex(glow.h, min(0.55, glow.s), 0.24)
        let g = hex(glow.h, max(0.55, glow.s), max(0.85, glow.b))
        let p = hex(pop.h, max(0.5, pop.s), max(0.9, pop.b))
        return ([base, mid, g, p], g)
    }

    private static func hueGap(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        let d = abs(a - b)
        return min(d, 1 - d)
    }
}
