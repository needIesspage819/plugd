import SwiftUI
import UIKit
import WidgetKit

/// Floating widget objects: frameless transparent art per theme (Resources/Cutouts/<theme>_c<n>.webp, made by tools/cutouts).
enum Cutouts {
    private static let cache = NSCache<NSString, UIImage>()
    static func image(_ theme: PlugdTheme, _ n: Int) -> UIImage? {
        let k = "\(theme.id)_c\(n)" as NSString
        if let c = cache.object(forKey: k) { return c }
        guard let u = StockArt.bundle.url(forResource: k as String, withExtension: "webp", subdirectory: "Cutouts"),
              let img = UIImage(contentsOfFile: u.path) else { return nil }
        cache.setObject(img, forKey: k); return img
    }

    /// The same art cropped to its visible pixels, for full-size use (charging screen).
    static func trimmed(_ theme: PlugdTheme, _ n: Int) -> UIImage? {
        let k = "\(theme.id)_c\(n)_t" as NSString
        if let c = cache.object(forKey: k) { return c }
        guard let img = image(theme, n), let cg = img.cgImage else { return nil }
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return img }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var x0 = w, y0 = h, x1 = -1, y1 = -1
        for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4 + 3] > 24 {
            x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
        } }
        guard x1 > x0, y1 > y0, let c = cg.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)) else { return img }
        let out = UIImage(cgImage: c, scale: img.scale, orientation: .up)
        cache.setObject(out, forKey: k); return out
    }
}

/// Floating real-photo object for a theme (widget + in-app preview).
struct StickerFace: View {
    let theme: PlugdTheme
    /// 1 = floating object, 3 = pop-out frame (falls back to 1 when a theme has none).
    var variant: Int = 1
    var body: some View {
        if let img = Cutouts.image(theme, variant) ?? Cutouts.image(theme, 1) {
            Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high).scaledToFit()
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ThemeArt(theme: theme, variant: 1)
        }
    }
}
