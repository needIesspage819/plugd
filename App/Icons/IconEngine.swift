import SwiftUI
import UIKit
import Network
import Combine

// MARK: - Icon packs

/// Hand-built icons for each theme (Resources/IconPacks/<theme>/<app>.jpg, made by tools/iconpacks).
/// Each theme builds its icons from its own material: lights, neon, metal, felt, pixels and so on.
enum IconPack {
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 300
        return c
    }()

    /// Photo pack: each app on its own real photo from the theme (IconPacks/<theme>/p/<app>.jpg).
    static func photo(_ app: CatalogApp, _ theme: PlugdTheme) -> UIImage? { image(app, theme, sub: "/p") }

    static func hasPhotos(_ theme: PlugdTheme) -> Bool {
        StockArt.hasPack("\(theme.id)_p") || Bundle.main.url(forResource: "instagram", withExtension: "jpg", subdirectory: "IconPacks/\(theme.id)/p") != nil
    }

    static func image(_ app: CatalogApp, _ theme: PlugdTheme, sub: String = "") -> UIImage? {
        let k = "\(theme.id)\(sub)/\(app.id)" as NSString
        if let c = cache.object(forKey: k) { return c }
        // Packed file first (tools/pack_iconpacks.py), loose JPEGs as the fallback for freshly generated packs.
        let packed = StockArt.pack(theme.id + (sub.isEmpty ? "" : "_p"))?.image(app.id)
        guard let img = packed ?? Bundle.main.url(forResource: app.id, withExtension: "jpg", subdirectory: "IconPacks/\(theme.id)\(sub)")
            .flatMap({ UIImage(contentsOfFile: $0.path) }) else { return nil }
        cache.setObject(img, forKey: k)
        return img
    }
}

// MARK: - Plugd's own icon on any theme

struct PlugdThemedIcon: View {
    let theme: PlugdTheme
    var size: CGFloat
    var rounded = true
    var body: some View {
        let light = theme.c0.luminance > 0.65
        ZStack {
            LinearGradient(colors: [theme.c1, theme.c0], startPoint: .topLeading, endPoint: .bottomTrailing)
            Image("PlugdGlyph").resizable().renderingMode(light ? .template : .original).scaledToFit()
                .foregroundStyle(Color(white: 0.12))
                .frame(height: size * 0.66)
                .shadow(color: .black.opacity(0.35), radius: size * 0.04, y: size * 0.02)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: rounded ? size * 0.225 : 0, style: .continuous))
    }
}

// MARK: - Photo icon for apps without a prebuilt one

/// Same look as the theme packs, built live: the app's logo in the theme's finish on a clean theme-coloured backdrop.
struct PhotoGlyphIcon: View {
    let app: CatalogApp
    let theme: PlugdTheme
    var size: CGFloat
    var rounded = true

    /// Same logo finishes as the prebuilt photo packs (tools/iconpacks/make_photo_packs.py FINISH).
    static let finishes: [String: String] = {
        var m: [String: String] = [:]
        for t in ["goldRush", "countdown", "gingerbread", "harvest", "goldenHour", "catppuccinLatte", "espresso"] { m[t] = "gold" }
        for t in ["cyberRed", "tokyoNeon", "neonVolt", "synthwave84", "vaporwave", "arcade", "lavaLamp", "tokyoNight", "brainrot", "auraFarm", "lightTrails"] { m[t] = "neon" }
        for t in ["carbon", "monoNoir", "midnightGlass", "nord", "oneDark", "villainHour"] { m[t] = "chrome" }
        for t in ["arctic", "frostbite", "northPole", "citySnow", "skiLodge", "alpine", "silentNight"] { m[t] = "frost" }
        for t in ["handheldGreen", "pixelQuest", "blockBuilder"] { m[t] = "pixel" }
        for t in ["popArt", "heroSplash", "stickerBomb"] { m[t] = "comic" }
        for t in ["chalkboard", "sketchbook"] { m[t] = "chalk" }
        for t in ["borealis", "jellyfish", "lavenderHaze", "candyPop", "milkyWay", "deepSpace", "sakuraNight", "catppuccin", "rosePine", "toyBox"] { m[t] = "holo" }
        for t in ["ember", "campfire", "volcano", "pumpkinNight", "desertNight", "sunsetDrive"] { m[t] = "ember" }
        for t in ["rainyDay", "poolDay", "oceanDeep", "koiPond", "tropical"] { m[t] = "glass" }
        for t in ["loveLetter", "crush", "bloom", "cherryBlossom", "hotCocoa"] { m[t] = "rose" }
        for t in ["forest", "matcha", "maple", "rainforest", "everforest", "gruvbox", "kanagawa"] { m[t] = "carved" }
        for t in ["haunt", "blockNight", "dracula", "nightOwl"] { m[t] = "slime" }
        m["thunder"] = "neon"
        for t in ["twinkle", "evergreen", "candyCane"] { m[t] = "lights" }
        for t in ["paperWhite", "solarized", "rosePineDawn"] { m[t] = "ink" }
        return m
    }()
    private var finish: String { Self.finishes[theme.id] ?? "white" }
    private var glow: Color? {
        switch finish {
        case "neon": return theme.accent
        case "ember": return Color(red: 1, green: 0.35, blue: 0)
        case "slime": return Color(red: 0.47, green: 1, blue: 0.35)
        case "holo": return .white.opacity(0.7)
        case "lights": return Color(red: 1, green: 0.8, blue: 0.35)
        default: return nil
        }
    }
    private var finishStyle: AnyShapeStyle {
        switch finish {
        case "gold": return AnyShapeStyle(LinearGradient(colors: [Color(red: 1, green: 0.93, blue: 0.63), Color(red: 0.69, green: 0.46, blue: 0.12), Color(red: 1, green: 0.88, blue: 0.5)], startPoint: .top, endPoint: .bottom))
        case "holo": return AnyShapeStyle(LinearGradient(colors: [Color(red: 1, green: 0.6, blue: 0.85), Color(red: 0.6, green: 0.85, blue: 1), Color(red: 0.75, green: 1, blue: 0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
        case "ember": return AnyShapeStyle(LinearGradient(colors: [Color(red: 1, green: 0.98, blue: 0.78), Color(red: 1, green: 0.47, blue: 0.08)], startPoint: .top, endPoint: .bottom))
        case "glass": return AnyShapeStyle(LinearGradient(colors: [.white, Color(red: 0.78, green: 0.92, blue: 1)], startPoint: .top, endPoint: .bottom).opacity(0.85))
        case "rose": return AnyShapeStyle(LinearGradient(colors: [Color(red: 1, green: 0.89, blue: 0.87), Color(red: 0.75, green: 0.43, blue: 0.43), Color(red: 1, green: 0.85, blue: 0.85)], startPoint: .top, endPoint: .bottom))
        case "carved": return AnyShapeStyle(Color(red: 0.1, green: 0.06, blue: 0.02).opacity(0.6))
        case "slime": return AnyShapeStyle(Color(red: 0.47, green: 1, blue: 0.35))
        case "ink": return AnyShapeStyle(Color(red: 0.2, green: 0.2, blue: 0.24))
        case "lights": return AnyShapeStyle(LinearGradient(colors: [Color(red: 1, green: 0.3, blue: 0.3), Color(red: 1, green: 0.85, blue: 0.35), Color(red: 0.35, green: 0.9, blue: 0.5)], startPoint: .topLeading, endPoint: .bottomTrailing))
        case "pixel": return AnyShapeStyle(Color(red: 0.86, green: 0.95, blue: 0.7))
        case "comic": return AnyShapeStyle(Color(red: 1, green: 0.84, blue: 0))
        case "chalk": return AnyShapeStyle(Color(white: 0.95).opacity(0.9))
        case "chrome": return AnyShapeStyle(LinearGradient(colors: [.white, Color(white: 0.42), Color(white: 0.92)], startPoint: .top, endPoint: .bottom))
        case "frost": return AnyShapeStyle(LinearGradient(colors: [.white, Color(red: 0.7, green: 0.85, blue: 1)], startPoint: .top, endPoint: .bottom))
        case "neon": return AnyShapeStyle(Color.white.mix(with: theme.accent, by: 0.3))
        default: return AnyShapeStyle(Color.white)
        }
    }

    var body: some View {
        // Like the prebuilt packs: the theme's subject photos (not the wallpaper) over a deep accent gradient.
        let k = app.id.unicodeScalars.reduce(17) { ($0 &* 31 &+ Int($1.value)) & 0x7fffffff }
        ZStack {
            LinearGradient(colors: [theme.accent.mix(with: .black, by: 0.6), theme.accent.mix(with: .black, by: 0.86)],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [theme.accent.opacity(0.28), .clear], center: .center, startRadius: 0, endRadius: size * 0.5)
            if let img = theme.widgetPhoto(k % 3) {
                // The theme's own subject photos (never the wallpaper), a different window per app.
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(width: size * 2.0, height: size * 2.0)
                    .offset(x: CGFloat(k % 5 - 2) * size * 0.22, y: CGFloat(k / 5 % 5 - 2) * size * 0.22)
                    .frame(width: size, height: size).clipped()
                    .blur(radius: size * 0.012)
                    .overlay(RadialGradient(colors: [.black.opacity(0.5), .black.opacity(0.05)], center: .center, startRadius: 0, endRadius: size * 0.5))
            }
            Group {
                if let g = GlyphBank.image(app) {
                    Image(uiImage: g).renderingMode(.template).resizable().scaledToFit().frame(width: size * 0.5, height: size * 0.5)
                } else {
                    Image(systemName: app.symbol).font(.system(size: size * 0.42, weight: .semibold))
                }
            }
            .foregroundStyle(finishStyle)
            .shadow(color: glow ?? .black.opacity(0.6), radius: size * (glow != nil ? 0.08 : 0.05), y: glow != nil ? 0 : size * 0.02)
            .shadow(color: glow?.opacity(0.8) ?? .clear, radius: size * 0.03)
        }
        .frame(width: size, height: size)
        .overlay(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: max(1, size * 0.02)))
        .clipShape(RoundedRectangle(cornerRadius: rounded ? size * 0.225 : 0, style: .continuous))
    }
}

// MARK: - Themed icon view

/// One themed app icon. `rounded` is off when exporting, because iOS rounds the corners itself.
struct ThemedIcon: View {
    let app: CatalogApp
    let theme: PlugdTheme
    var style: IconStyle? = nil
    var size: CGFloat = 60
    var rounded = true
    var custom: UIImage? = nil
    var monogram = false

    init(app: CatalogApp, theme: PlugdTheme, style: IconStyle? = nil, size: CGFloat = 60, rounded: Bool = true, custom: UIImage? = nil, monogram: Bool = false) {
        self.app = app
        // A mixed theme draws the icons of the theme they were borrowed from.
        self.theme = theme.iconSource
        self.style = style
        self.size = size
        self.rounded = rounded
        self.custom = custom
        self.monogram = monogram
    }

    var body: some View {
        let s = style ?? theme.iconStyle
        if app.id == "plugd", custom == nil, IconPack.image(app, theme, sub: s == .photo ? "/p" : "") == nil {
            // Plugd keeps its own liquid-glass P; only the plate behind it follows the theme.
            PlugdThemedIcon(theme: theme, size: size, rounded: rounded)
        } else if s == .theme, custom == nil, !monogram, let packed = IconPack.image(app, theme) {
            Image(uiImage: packed).resizable().interpolation(.high)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: rounded ? size * 0.225 : 0, style: .continuous))
        } else if s == .photo, custom == nil, !monogram, let packed = IconPack.photo(app, theme) {
            Image(uiImage: packed).resizable().interpolation(.high)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: rounded ? size * 0.225 : 0, style: .continuous))
        } else if s == .photo, custom == nil, !monogram, theme.widgetPhoto(0) != nil {
            // Apps outside the prebuilt pack get the same look live: real photo, real logo, the theme's finish.
            PhotoGlyphIcon(app: app, theme: theme, size: size, rounded: rounded)
        } else if s == .theme, custom == nil {
            MaterialIcon(app: app, theme: theme, size: size, rounded: rounded, monogram: monogram)
        } else {
            classic(s)
        }
    }

    private func classic(_ s: IconStyle) -> some View {
        ZStack {
            if let custom {
                Image(uiImage: custom).resizable().scaledToFill()
            } else {
                IconBackground(theme: theme, style: s, size: size, seed: app.id.unicodeScalars.reduce(0) { $0 &* 31 &+ Int($1.value) })
                glyph(for: s)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: rounded ? size * 0.225 : 0, style: .continuous))
    }

    @ViewBuilder
    private func glyph(for s: IconStyle) -> some View {
        if s == .real3D, !monogram, let art = StockArt.icon3D(for: app) {
            Image(uiImage: art).resizable().interpolation(.high)
                .frame(width: size * 0.7, height: size * 0.7)
                .shadow(color: .black.opacity(0.4), radius: size * 0.06, y: size * 0.04)
        } else {
            plainGlyph(for: s)
        }
    }

    @ViewBuilder
    private func plainGlyph(for s: IconStyle) -> some View {
        let content = Group {
            if monogram {
                Text(app.initial).font(.system(size: size * 0.5, weight: .bold, design: theme.fontDesign))
            } else {
                Image(systemName: app.symbol).font(.system(size: size * 0.42, weight: s == .outline || s == .mono ? .regular : .semibold))
            }
        }
        switch s {
        case .gradient:
            content.foregroundStyle(.white).shadow(color: .black.opacity(0.18), radius: size * 0.04, y: size * 0.02)
        case .glass:
            content.foregroundStyle(theme.glyph)
        case .neon:
            content.foregroundStyle(theme.accent)
                .shadow(color: theme.accent.opacity(0.9), radius: size * 0.08)
                .shadow(color: theme.accent.opacity(0.6), radius: size * 0.18)
        case .mono:
            content.foregroundStyle(theme.glyph)
        case .soft:
            content.foregroundStyle(theme.glyph)
        case .outline:
            content.foregroundStyle(theme.glyph)
        case .comic:
            ZStack {
                content.foregroundStyle(.black).offset(x: size * 0.035, y: size * 0.04)
                content.foregroundStyle(.white)
                    .shadow(color: .black, radius: 0, x: 1, y: 0).shadow(color: .black, radius: 0, x: -1, y: 0)
                    .shadow(color: .black, radius: 0, x: 0, y: 1).shadow(color: .black, radius: 0, x: 0, y: -1)
            }
            .rotationEffect(.degrees(-6))
        case .blocky:
            ZStack {
                content.foregroundStyle(.black.opacity(0.45)).offset(x: size * 0.03, y: size * 0.03)
                content.foregroundStyle(.white)
            }
        case .pixel:
            ZStack {
                content.foregroundStyle(theme.c0).offset(x: size * 0.035, y: size * 0.035)
                content.foregroundStyle(theme.accent)
            }
            .fontDesign(.monospaced)
        case .sticker:
            content.foregroundStyle(theme.c2)
                .shadow(color: .white, radius: 0, x: size * 0.025, y: 0).shadow(color: .white, radius: 0, x: -size * 0.025, y: 0)
                .shadow(color: .white, radius: 0, x: 0, y: size * 0.025).shadow(color: .white, radius: 0, x: 0, y: -size * 0.025)
                .shadow(color: .black.opacity(0.35), radius: size * 0.03, y: size * 0.03)
                .rotationEffect(.degrees(-8))
        case .doodle:
            content.foregroundStyle(theme.c3).rotationEffect(.degrees(-5))
        case .photo, .real3D, .theme:
            content.foregroundStyle(.white)
                .shadow(color: .black.opacity(0.55), radius: size * 0.05, y: size * 0.02)
        }
    }
}

private struct IconBackground: View {
    let theme: PlugdTheme
    let style: IconStyle
    let size: CGFloat
    var seed: Int = 0

    var body: some View {
        switch style {
        case .real3D, .theme:
            ZStack {
                // Theme subject photo over a clean accent gradient; never a slice of the wallpaper (user, Dec 17).
                LinearGradient(colors: [theme.accent.mix(with: .black, by: 0.6), theme.accent.mix(with: .black, by: 0.86)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [theme.accent.opacity(0.28), .clear], center: .center, startRadius: 0, endRadius: size * 0.6)
                let K = seed & 0x7fffffff
                if let img = theme.widgetPhoto(K % 3) {
                    // The theme's own subject photos (never the wallpaper), a different window per app.
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: size * 2.0, height: size * 2.0)
                        .offset(x: CGFloat(K % 5 - 2) * size * 0.22, y: CGFloat(K / 5 % 5 - 2) * size * 0.22)
                        .frame(width: size, height: size).clipped()
                        .blur(radius: size * 0.012)
                        .overlay(RadialGradient(colors: [.black.opacity(0.5), .black.opacity(0.05)], center: .center, startRadius: 0, endRadius: size * 0.5))
                }
                LinearGradient(colors: [.white.opacity(0.3), .white.opacity(0.0)], startPoint: .top, endPoint: .center)
                RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom),
                                  lineWidth: max(1, size * 0.018))
            }
        case .photo:
            ZStack {
                LinearGradient(colors: [theme.accent.mix(with: .black, by: 0.55), theme.accent.mix(with: .black, by: 0.85)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [theme.accent.opacity(0.3), .clear], center: .center, startRadius: 0, endRadius: size * 0.6)
                let K = seed & 0x7fffffff
                if let img = theme.widgetPhoto(K % 3) {
                    // The theme's own subject photos (never the wallpaper), a different window per app.
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: size * 2.0, height: size * 2.0)
                        .offset(x: CGFloat(K % 5 - 2) * size * 0.22, y: CGFloat(K / 5 % 5 - 2) * size * 0.22)
                        .frame(width: size, height: size).clipped()
                        .blur(radius: size * 0.012)
                        .overlay(RadialGradient(colors: [.black.opacity(0.5), .black.opacity(0.05)], center: .center, startRadius: 0, endRadius: size * 0.5))
                }
                RoundedRectangle(cornerRadius: size * 0.225, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: max(1, size * 0.02))
            }
        case .gradient:
            LinearGradient(colors: [theme.c2, theme.accent], startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay(LinearGradient(colors: [.white.opacity(0.28), .clear], startPoint: .top, endPoint: .center))
        case .glass:
            ZStack {
                LinearGradient(colors: [theme.c1, theme.c0], startPoint: .topLeading, endPoint: .bottomTrailing)
                LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom)
                RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: max(1, size * 0.02))
            }
        case .neon:
            ZStack {
                theme.c0
                RadialGradient(colors: [theme.accent.opacity(0.22), .clear], center: .center, startRadius: 0, endRadius: size * 0.6)
                RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                    .strokeBorder(theme.accent.opacity(0.75), lineWidth: max(1, size * 0.025))
                    .padding(size * 0.06)
                    .shadow(color: theme.accent.opacity(0.8), radius: size * 0.05)
            }
        case .mono:
            theme.c1
        case .soft:
            ZStack {
                LinearGradient(colors: [theme.c1, theme.c1.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                Circle().fill(theme.c2.opacity(0.35)).frame(width: size * 0.9).offset(x: size * 0.3, y: size * 0.32)
            }
        case .outline:
            ZStack {
                theme.c0
                RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                    .strokeBorder(theme.glyph.opacity(0.85), lineWidth: max(1, size * 0.018))
                    .padding(size * 0.1)
            }
        case .comic:
            ZStack {
                theme.accent
                Canvas { ctx, sz in
                    let step = sz.width / 7
                    for r in 0..<8 { for c in 0..<8 {
                        let rad = step * 0.32 * CGFloat(r + c) / 14
                        let x = CGFloat(c) * step + (r % 2 == 0 ? 0 : step / 2), y = CGFloat(r) * step
                        ctx.fill(Path(ellipseIn: CGRect(x: x - rad, y: y - rad, width: rad * 2, height: rad * 2)), with: .color(.black.opacity(0.22)))
                    } }
                }
                RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                    .strokeBorder(.black, lineWidth: max(2, size * 0.06))
            }
        case .blocky:
            ZStack {
                theme.c2
                LinearGradient(colors: [.white.opacity(0.35), .clear], startPoint: .topLeading, endPoint: .center)
                Rectangle().strokeBorder(theme.c2.mix(with: .black, by: 0.45), lineWidth: max(2, size * 0.09))
                Rectangle().strokeBorder(.white.opacity(0.25), lineWidth: max(1, size * 0.03)).padding(size * 0.09)
            }
        case .pixel:
            ZStack {
                theme.c1
                Canvas { ctx, sz in
                    let n = 10, p = sz.width / CGFloat(n)
                    for r in 0..<n { for c in 0..<n where (r + c) % 2 == 0 {
                        ctx.fill(Path(CGRect(x: CGFloat(c) * p, y: CGFloat(r) * p, width: p, height: p)), with: .color(.white.opacity(0.05)))
                    } }
                    // Stepped pixel frame
                    for i in 0..<n {
                        for (x, y) in [(i, 0), (i, n - 1), (0, i), (n - 1, i)] {
                            ctx.fill(Path(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p, height: p)), with: .color(theme.accent.opacity(0.9)))
                        }
                    }
                }
            }
        case .sticker:
            ZStack {
                LinearGradient(colors: [theme.c1, theme.c0], startPoint: .top, endPoint: .bottom)
                Circle().fill(theme.c3.opacity(0.35)).frame(width: size * 0.5).offset(x: -size * 0.28, y: -size * 0.3)
            }
        case .doodle:
            ZStack {
                theme.c0
                VStack(spacing: size * 0.14) { ForEach(0..<6, id: \.self) { _ in Rectangle().fill(theme.c2.opacity(0.35)).frame(height: 1) } }
                Circle().stroke(theme.accent.opacity(0.8), style: StrokeStyle(lineWidth: max(1.5, size * 0.03), lineCap: .round, dash: [size * 0.5, size * 0.04]))
                    .padding(size * 0.12).rotationEffect(.degrees(20))
            }
        }
    }
}

// MARK: - Store

/// Which apps are picked, custom apps, custom photos and edited links. Saved to Documents.
@MainActor
final class IconStore: ObservableObject {
    static let shared = IconStore()

    struct Saved: Codable {
        var selected: [String] = []
        var customApps: [CatalogApp] = []
        var urlOverrides: [String: String] = [:]
        var labelOverrides: [String: String] = [:]
        var style: IconStyle? = nil
        var hideLabels = false
        var monogram = false
    }

    @Published var saved = Saved() { didSet { persist() } }
    @Published private(set) var photos: [String: UIImage] = [:]

    private var folder: URL {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("icons", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    private var file: URL { folder.appendingPathComponent("iconstore.json") }

    init() {
        if let data = try? Data(contentsOf: file), let s = try? JSONDecoder().decode(Saved.self, from: data) {
            saved = s
            // Old default (Apple apps first): swap for the starter mix.
            if saved.selected == AppCatalog.all.filter({ $0.popular }).prefix(24).map({ $0.id }) { saved.selected = AppCatalog.starter.map { $0.id } }
        } else {
            // First run: start from the apps this phone really has.
            saved.selected = onPhoneIDs()
        }
        if Snapshot.isOn {
            saved.selected = AppCatalog.starter.map { $0.id }
        }
        loadPhotos()
    }

    var allApps: [CatalogApp] { saved.customApps + AppCatalog.all }

    func app(_ id: String) -> CatalogApp? { allApps.first { $0.id == id } }

    /// Picked apps that are on this phone. Apps iOS says are missing are skipped, so no dead icons.
    var selectedApps: [CatalogApp] {
        saved.selected.compactMap { app($0) }.filter { Snapshot.isOn || !InstalledApps.isMissing($0) }
    }

    /// Picked apps that aren't on this phone (left out of the icon pack).
    var missingApps: [CatalogApp] {
        Snapshot.isOn ? [] : saved.selected.compactMap { app($0) }.filter { InstalledApps.isMissing($0) }
    }

    func isSelected(_ id: String) -> Bool { saved.selected.contains(id) }

    /// Apps on this phone: starter apps iOS doesn't rule out, plus every other app iOS confirms (Apple apps aside, there are too many).
    func onPhoneIDs() -> [String] {
        InstalledApps.refresh()
        let confirmed = allApps.filter { $0.category != .apple && InstalledApps.check($0) == true }
        var ids: [String] = []
        for a in AppCatalog.starter.filter({ InstalledApps.check($0) != false }) + confirmed where !ids.contains(a.id) { ids.append(a.id) }
        return ids
    }

    /// Picks or unpicks many apps in one save.
    func setPicked(_ ids: [String], _ on: Bool) {
        if on {
            var s = saved.selected
            for id in ids where !s.contains(id) { s.append(id) }
            saved.selected = s
        } else {
            let drop = Set(ids)
            saved.selected.removeAll { drop.contains($0) }
        }
    }

    func toggle(_ id: String) {
        if let i = saved.selected.firstIndex(of: id) { saved.selected.remove(at: i) } else { saved.selected.append(id) }
    }

    func url(for app: CatalogApp) -> String { saved.urlOverrides[app.id] ?? app.url }
    func label(for app: CatalogApp) -> String { saved.labelOverrides[app.id] ?? app.name }

    func setPhoto(_ image: UIImage?, for id: String) {
        let path = folder.appendingPathComponent("\(id).png")
        if let image, let data = image.squareCropped(to: 512).pngData() {
            try? data.write(to: path)
            photos[id] = UIImage(data: data)
        } else {
            try? FileManager.default.removeItem(at: path)
            photos[id] = nil
        }
    }

    func addCustom(name: String, url: String, symbol: String) {
        var app = CatalogApp(id: "custom-" + UUID().uuidString.prefix(8).lowercased(), name: name, url: url, symbol: symbol, category: .custom, brandHex: "888888")
        if app.name.isEmpty { app.name = "App" }
        saved.customApps.insert(app, at: 0)
        saved.selected.insert(app.id, at: 0)
    }

    func removeCustom(_ id: String) {
        saved.customApps.removeAll { $0.id == id }
        saved.selected.removeAll { $0 == id }
        setPhoto(nil, for: id)
    }

    private func loadPhotos() {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for f in files where f.pathExtension == "png" {
            if let img = UIImage(contentsOfFile: f.path) { photos[f.deletingPathExtension().lastPathComponent] = img }
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(saved) { try? data.write(to: file) }
    }
}

extension UIImage {
    func squareCropped(to side: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let scale = max(side / size.width, side / size.height)
            let w = size.width * scale, h = size.height * scale
            draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
        }
    }
}

// MARK: - Profile (icon pack) builder

enum IconPackBuilder {
    /// Renders one icon to PNG at 180 px (what iOS uses for home screen web clips) times 2 for sharpness.
    @MainActor
    static func png(app: CatalogApp, theme: PlugdTheme, style: IconStyle, custom: UIImage?, monogram: Bool) -> Data? {
        let view = ThemedIcon(app: app, theme: theme, style: style, size: 180, rounded: false, custom: custom, monogram: monogram)
        let r = ImageRenderer(content: view)
        r.scale = 2
        return r.uiImage?.pngData()
    }

    /// Builds a .mobileconfig file with one home screen icon per app. Yields after each icon so the UI keeps drawing.
    @MainActor
    static func build(apps: [CatalogApp], theme: PlugdTheme, store: IconStore, fullScreen: Bool) async -> Data? {
        let style = store.saved.style ?? theme.iconStyle
        var payloads: [[String: Any]] = []
        for app in apps {
            guard let png = png(app: app, theme: theme, style: style, custom: store.photos[app.id], monogram: store.saved.monogram) else { continue }
            let uuid = UUID().uuidString
            let label = store.saved.hideLabels ? "\u{2800}" : store.label(for: app)
            payloads.append([
                "PayloadType": "com.apple.webClip.managed",
                "PayloadVersion": 1,
                "PayloadIdentifier": "com.plugd.icon.\(app.id).\(uuid)",
                "PayloadUUID": uuid,
                "PayloadDisplayName": "\(store.label(for: app)) icon",
                "Label": label,
                "URL": store.url(for: app),
                "Icon": png,
                "IsRemovable": true,
                "FullScreen": fullScreen,
                "Precomposed": true,
            ])
            await Task.yield()
        }
        guard !payloads.isEmpty else { return nil }
        let uuid = UUID().uuidString
        let root: [String: Any] = [
            "PayloadType": "Configuration",
            "PayloadVersion": 1,
            "PayloadIdentifier": "com.plugd.iconpack.\(uuid)",
            "PayloadUUID": uuid,
            "PayloadDisplayName": "Plugd · \(theme.name) icons",
            "PayloadDescription": "\(payloads.count) themed home screen icons made in Plugd. Remove this profile in Settings > General > VPN & Device Management to delete them all at once.",
            "PayloadOrganization": "Plugd",
            "PayloadRemovalDisallowed": false,
            "PayloadContent": payloads,
        ]
        return try? PropertyListSerialization.data(fromPropertyList: root, format: .xml, options: 0)
    }

    static func saveToTemp(_ data: Data, themeName: String) -> URL? {
        let name = "Plugd-\(themeName.replacingOccurrences(of: " ", with: "-"))-icons.mobileconfig"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try data.write(to: url); return url } catch { return nil }
    }
}

// MARK: - Tiny local web server so Safari can install the profile

/// iOS only installs profiles opened in Safari, so Plugd serves the file on this phone for a few minutes.
/// The server is waited on until it is really listening before Safari opens, it survives a second tap (it
/// reuses the running listener and only swaps the file), and it restarts when you come back to Plugd.
@MainActor
final class ProfileServer {
    static let shared = ProfileServer()
    #if targetEnvironment(simulator)
    static let isSimulator = true
    #else
    static let isSimulator = false
    #endif
    static let simulatorNote = "Installing icons only works on a real iPhone. This preview can't open the installer, so nothing is wrong with your setup."

    private(set) var port: UInt16 = 8833
    private var listener: NWListener?
    private var ready = false
    private let box = PayloadBox()
    private var bgTask: UIBackgroundTaskIdentifier = .invalid
    private var stopTask: Task<Void, Never>?
    private var until = Date.distantPast

    func serve(_ data: Data) async -> URL? {
        box.set(data)
        if listener == nil || !ready { await startListener() }
        guard ready else { return nil }
        keepAlive()
        return URL(string: "http://127.0.0.1:\(port)/plugd.mobileconfig")
    }

    /// Called when Plugd comes back to the front: if Safari may still need the file, listen again.
    func resumeIfNeeded() {
        guard Date() < until, box.get() != nil, listener == nil || !ready else { return }
        Task { await startListener(); if ready { keepAlive(extend: false) } }
    }

    private func startListener() async {
        stopListener()
        for p in UInt16(8833)...UInt16(8840) {
            guard let nwPort = NWEndpoint.Port(rawValue: p) else { continue }
            // Loopback only: Safari on this phone is the only client, nobody else on the Wi-Fi.
            let params = NWParameters.tcp
            params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: nwPort)
            guard let l = try? NWListener(using: params) else { continue }
            l.newConnectionHandler = ProfileServer.handler(box: box)
            let once = OnceFlag()
            let ok: Bool = await withCheckedContinuation { c in
                l.stateUpdateHandler = { st in
                    switch st {
                    case .ready: if once.fire() { c.resume(returning: true) }
                    case .failed, .cancelled: if once.fire() { c.resume(returning: false) }
                    default: break
                    }
                }
                l.start(queue: .global(qos: .userInitiated))
                DispatchQueue.global().asyncAfter(deadline: .now() + 2) { if once.fire() { c.resume(returning: false) } }
            }
            if ok {
                l.stateUpdateHandler = { [weak self] st in
                    switch st {
                    case .failed, .cancelled: Task { @MainActor in if self?.listener === l { self?.ready = false; self?.listener = nil } }
                    default: break
                    }
                }
                listener = l; port = p; ready = true
                return
            }
            l.cancel()
        }
    }

    private func keepAlive(extend: Bool = true) {
        if extend { until = Date().addingTimeInterval(300) }
        if bgTask == .invalid {
            bgTask = UIApplication.shared.beginBackgroundTask(withName: "plugd-profile") { [weak self] in
                Task { @MainActor in self?.endBackground() }
            }
        }
        stopTask?.cancel()
        let left = max(1, until.timeIntervalSinceNow)
        stopTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(left))
            if !Task.isCancelled { self?.stop() }
        }
    }

    /// Built outside the main actor because NWListener calls it on a background queue.
    nonisolated private static func handler(box: PayloadBox) -> @Sendable (NWConnection) -> Void {
        { conn in handle(conn, box: box) }
    }

    nonisolated private static func handle(_ conn: NWConnection, box: PayloadBox) {
        conn.start(queue: .global(qos: .userInitiated))
        conn.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, _, _ in
            let request = String(data: data ?? Data(), encoding: .utf8) ?? ""
            let firstLine = request.components(separatedBy: "\r\n").first ?? ""
            var out: Data
            if firstLine.contains("/plugd.mobileconfig"), let body = box.get() {
                let header = "HTTP/1.1 200 OK\r\nContent-Type: application/x-apple-aspen-config\r\nContent-Disposition: attachment; filename=\"Plugd-icons.mobileconfig\"\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
                out = Data(header.utf8)
                out.append(body)
            } else {
                out = Data("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
            }
            conn.send(content: out, completion: .contentProcessed { _ in conn.cancel() })
        }
    }

    private func stopListener() {
        listener?.stateUpdateHandler = nil
        listener?.cancel(); listener = nil
        ready = false
    }

    private func endBackground() {
        if bgTask != .invalid {
            UIApplication.shared.endBackgroundTask(bgTask)
            bgTask = .invalid
        }
    }

    func stop() {
        stopTask?.cancel(); stopTask = nil
        until = .distantPast
        stopListener()
        box.set(nil)
        endBackground()
    }
}

/// The profile bytes, read by the server's background queue.
final class PayloadBox: @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?
    func set(_ d: Data?) { lock.lock(); data = d; lock.unlock() }
    func get() -> Data? { lock.lock(); defer { lock.unlock() }; return data }
}

/// Lets a continuation be resumed exactly once from several callbacks.
final class OnceFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    func fire() -> Bool { lock.lock(); defer { lock.unlock() }; if done { return false }; done = true; return true }
}
