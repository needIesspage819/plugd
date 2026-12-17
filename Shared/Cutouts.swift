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
