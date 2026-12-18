import SwiftUI

// MARK: - Style choices

enum IconStyle: String, CaseIterable, Codable, Identifiable {
    case theme, real3D, gradient, glass, neon, mono, soft, outline, comic, blocky, pixel, sticker, doodle, photo
    var id: String { rawValue }
    var label: String {
        switch self {
        case .theme: return "Theme"
        case .real3D: return "3D"
        case .gradient: return "Gradient"
        case .glass: return "Glass"
        case .neon: return "Neon"
        case .mono: return "Mono"
        case .soft: return "Soft"
        case .outline: return "Outline"
        case .comic: return "Comic"
        case .blocky: return "Blocky"
        case .pixel: return "Pixel"
        case .sticker: return "Sticker"
        case .doodle: return "Doodle"
        case .photo: return "Photo"
        }
    }
}

enum WallStyle: String, CaseIterable, Codable, Identifiable {
    case mesh, aurora, orbs, waves, grid, dusk, minimal, snow, bokeh, stars, comic, blocks, pixel, chaos, doodle
    var id: String { rawValue }
    var label: String {
        switch self {
        case .mesh: return "Mesh"
        case .aurora: return "Aurora"
        case .orbs: return "Orbs"
        case .waves: return "Waves"
        case .grid: return "Grid"
        case .dusk: return "Horizon"
        case .minimal: return "Minimal"
        case .snow: return "Snowfall"
        case .bokeh: return "Lights"
        case .stars: return "Night Sky"
        case .comic: return "Comic"
        case .blocks: return "Block World"
        case .pixel: return "Pixel"
        case .chaos: return "Brainrot"
        case .doodle: return "Doodle"
        }
    }
}

enum ChargeStyle: String, CaseIterable, Codable, Identifiable {
    case liquid, orb, rings, digits, bars, object, develop, portal, neon, jar, tv, globe, lava, candle, aquarium, aurora, orbit, glass, vortex, plasma
    var id: String { rawValue }
    var label: String {
        switch self {
        case .liquid: return "Liquid"
        case .orb: return "Pulse Orb"
        case .rings: return "Rings"
        case .digits: return "Big Digits"
        case .bars: return "Equalizer"
        case .object: return "Floating Object"
        case .develop: return "Instant Photo"
        case .portal: return "Photo Portal"
        case .neon: return "Neon Sign"
        case .jar: return "Power Jar"
        case .tv: return "Retro TV"
        case .globe: return "Snow Globe"
        case .lava: return "Lava Lamp"
        case .candle: return "Candle"
        case .aquarium: return "Fish Tank"
        case .aurora: return "Aurora"
        case .orbit: return "Orbit"
        case .glass: return "Glass Orb"
        case .vortex: return "Vortex"
        case .plasma: return "Plasma Ring"
        }
    }
    var symbol: String {
        switch self {
        case .liquid: return "drop.fill"
        case .orb: return "circle.hexagongrid.fill"
        case .rings: return "circle.circle"
        case .digits: return "textformat.123"
        case .bars: return "chart.bar.fill"
        case .object: return "sparkles"
        case .develop: return "photo.on.rectangle"
        case .portal: return "circle.dashed.inset.filled"
        case .neon: return "lightbulb.max.fill"
        case .jar: return "waterbottle.fill"
        case .tv: return "tv.fill"
        case .globe: return "snowflake"
        case .lava: return "lamp.table.fill"
        case .candle: return "flame.fill"
        case .aquarium: return "fish.fill"
        case .aurora: return "sun.haze.fill"
        case .orbit: return "atom"
        case .glass: return "circle.lefthalf.filled"
        case .vortex: return "tornado"
        case .plasma: return "bolt.circle.fill"
        }
    }
}

/// Code-made animated screens. Drawn live in the app and exported as Live Photos or videos.
enum LiveScene: String, CaseIterable, Codable, Identifiable {
    case snowfall, holidayLights, fireworks, aurora, fireflies, liquid, starfield, rain, embers, lava, petals, leaves, hearts
    var id: String { rawValue }
    var label: String {
        switch self {
        case .snowfall: return "Snowfall"
        case .holidayLights: return "Holiday Lights"
        case .fireworks: return "Fireworks"
        case .aurora: return "Aurora"
        case .fireflies: return "Fireflies"
        case .liquid: return "Liquid"
        case .starfield: return "Warp"
        case .rain: return "Night Rain"
        case .embers: return "Embers"
        case .lava: return "Lava Lamp"
        case .petals: return "Petals"
        case .leaves: return "Falling Leaves"
        case .hearts: return "Hearts"
        }
    }
    var symbol: String {
        switch self {
        case .snowfall: return "snowflake"
        case .holidayLights: return "lightbulb.fill"
        case .fireworks: return "sparkles"
        case .aurora: return "wind"
        case .fireflies: return "sparkle"
        case .liquid: return "drop.fill"
        case .starfield: return "star.fill"
        case .rain: return "cloud.rain.fill"
        case .embers: return "flame.fill"
        case .lava: return "circle.hexagongrid.fill"
        case .petals: return "camera.macro"
        case .leaves: return "leaf.fill"
        case .hearts: return "heart.fill"
        }
    }
    static func suggested(for wall: WallStyle) -> LiveScene {
        switch wall {
        case .mesh: return .liquid
        case .aurora: return .aurora
        case .orbs: return .lava
        case .waves: return .liquid
        case .grid: return .starfield
        case .dusk: return .embers
        case .minimal: return .fireflies
        case .snow: return .snowfall
        case .bokeh: return .holidayLights
        case .stars: return .starfield
        case .comic: return .fireworks
        case .blocks: return .starfield
        case .pixel: return .starfield
        case .chaos: return .hearts
        case .doodle: return .petals
        }
    }
}

enum ThemeFont: String, CaseIterable, Codable, Identifiable {
    case rounded, standard, serif, mono
    var id: String { rawValue }
    var design: Font.Design {
        switch self {
        case .rounded: return .rounded
        case .standard: return .default
        case .serif: return .serif
        case .mono: return .monospaced
        }
    }
    var label: String {
        switch self {
        case .rounded: return "Rounded"
        case .standard: return "Classic"
        case .serif: return "Serif"
        case .mono: return "Mono"
        }
    }
}

// MARK: - Theme

/// One look for the whole phone: wallpaper, icons, charging screen and widgets.
struct PlugdTheme: Identifiable, Hashable, Codable {
    var id: String
    var name: String
    var vibe: String
    /// Four colors, darkest/base first.
    var palette: [String]
    var accentHex: String
    var glyphHex: String
    var iconStyle: IconStyle
    var wallStyle: WallStyle
    var chargeStyle: ChargeStyle
    var font: ThemeFont
    var isDark: Bool
    var tags: [String] = []
    var isCustom: Bool = false
    /// Animated live screen that suits this theme.
    var live: LiveScene? = nil
    /// Where an open-source palette came from, with its license.
    var credit: String? = nil
    /// Photo themes: file names in Documents/PhotoThemes. First is the wallpaper, the rest fill widgets.
    var photos: [String]? = nil
    /// Theme Mixer: borrow the icons or the floating objects of another built-in theme.
    var iconsFrom: String? = nil
    var objectsFrom: String? = nil
    /// An imported copy has its own record ID but keeps the sender's visual seed.
    var sharedAppearanceID: String? = nil

    var appearanceID: String { sharedAppearanceID ?? id }

    var iconSource: PlugdTheme { iconsFrom.map { ThemeLibrary.theme(id: $0) } ?? self }
    var objectSource: PlugdTheme { objectsFrom.map { ThemeLibrary.theme(id: $0) } ?? self }

    var hasPhotos: Bool { !(photos ?? []).isEmpty }
    /// The nth photo, wrapping. Nil in the widget extension (it can't see the app's files).
    /// Tall photos (wallpapers). Bundled widget squares end in "_w1", "_w2"...
    var wallPhotos: [String] { let all = photos ?? []; let tall = all.filter { !$0.contains("_w") }; return tall.isEmpty ? all : tall }
    var widgetPhotos: [String] { (photos ?? []).filter { $0.contains("_w") } }
    func wallPhoto(_ n: Int) -> UIImage? {
        let p = wallPhotos; guard !p.isEmpty else { return nil }
        return PhotoBank.image(p[((n % p.count) + p.count) % p.count])
    }
    /// Square photos for widgets; falls back to the theme's other photos.
    func widgetPhoto(_ n: Int) -> UIImage? {
        let p = widgetPhotos
        guard !p.isEmpty else { let c = plainPhotos.count; return c > 1 ? photo(1 + n % (c - 1)) : nil }
        return PhotoBank.image(p[n % p.count])
    }
    /// Every bundled photo except the scrapbook collages ("_k1"), which only make sense as a whole wallpaper.
    var plainPhotos: [String] { (photos ?? []).filter { !$0.contains("_k") } }
    func photo(_ n: Int) -> UIImage? {
        let p = plainPhotos; guard !p.isEmpty else { return nil }
        return PhotoBank.image(p[((n % p.count) + p.count) % p.count])
    }

    var liveScene: LiveScene { live ?? LiveScene.suggested(for: wallStyle) }

    var colors: [Color] { palette.map { Color(hex: $0) } }
    var c0: Color { Color(hex: palette[0]) }
    var c1: Color { Color(hex: palette[min(1, palette.count - 1)]) }
    var c2: Color { Color(hex: palette[min(2, palette.count - 1)]) }
    var c3: Color { Color(hex: palette[min(3, palette.count - 1)]) }
    var accent: Color { Color(hex: accentHex) }
    var glyph: Color { Color(hex: glyphHex) }
    /// Text color that reads on the theme's base.
    var ink: Color { isDark ? .white : Color(hex: "151515") }
    var inkSoft: Color { ink.opacity(0.62) }
    var scheme: ColorScheme { isDark ? .dark : .light }
    var fontDesign: Font.Design { font.design }

    var fill: LinearGradient {
        LinearGradient(colors: [c2, accent], startPoint: .bottomLeading, endPoint: .topTrailing)
    }
    var base: LinearGradient {
        LinearGradient(colors: [c0, c1], startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Library

enum ThemeLibrary {
    /// Every built-in theme, with its real art when the app ships some.
    static let all: [PlugdTheme] = (core + seasonal + places + art + openSource).map(StockArt.dress)
    /// Themes shown in the app: only ones with real wallpapers (no drawn art).
    static let gallery: [PlugdTheme] = {
        let g = all.filter(\.hasPhotos)
        return g.isEmpty ? all : g
    }()

    static let core: [PlugdTheme] = [
        PlugdTheme(id: "neonVolt", name: "Neon Volt", vibe: "Electric lime on deep navy",
                   palette: ["070B16", "13235E", "00D4FF", "7CFF4F"], accentHex: "7CFF4F", glyphHex: "7CFF4F",
                   iconStyle: .neon, wallStyle: .mesh, chargeStyle: .liquid, font: .rounded, isDark: true,
                   tags: ["Dark", "Neon"]),
        PlugdTheme(id: "midnightGlass", name: "Midnight Glass", vibe: "Frosted glass at 2 a.m.",
                   palette: ["05060A", "151A28", "36415C", "8FA6D6"], accentHex: "A9C1FF", glyphHex: "E6ECFF",
                   iconStyle: .glass, wallStyle: .aurora, chargeStyle: .rings, font: .standard, isDark: true,
                   tags: ["Dark", "Minimal"]),
        PlugdTheme(id: "sunsetDrive", name: "Sunset Drive", vibe: "Pink dusk on a snowy road",
                   palette: ["241C2B", "5A4560", "E89AAF", "F8D5CB"], accentHex: "FF9BB3", glyphHex: "FFFFFF",
                   iconStyle: .gradient, wallStyle: .dusk, chargeStyle: .orb, font: .rounded, isDark: true,
                   tags: ["Dark", "Warm"]),
        PlugdTheme(id: "matcha", name: "Matcha", vibe: "Calm greens, soft paper",
                   palette: ["EEF3E8", "C5D8B4", "7A9A66", "2F4A2A"], accentHex: "4F7A3F", glyphHex: "2F4A2A",
                   iconStyle: .soft, wallStyle: .waves, chargeStyle: .digits, font: .serif, isDark: false,
                   tags: ["Light", "Soft"]),
        PlugdTheme(id: "cherryBlossom", name: "Cherry Blossom", vibe: "Pink petals, spring light",
                   palette: ["FFF2F5", "FFCADA", "F38BA8", "A63D62"], accentHex: "E05A84", glyphHex: "A63D62",
                   iconStyle: .soft, wallStyle: .orbs, chargeStyle: .orb, font: .rounded, isDark: false,
                   tags: ["Light", "Soft", "Warm"]),
        PlugdTheme(id: "oceanDeep", name: "Ocean Deep", vibe: "Violet glow in the blue deep",
                   palette: ["020A1C", "0B2A57", "3D6FB8", "C9A7FF"], accentHex: "B388FF", glyphHex: "EDE2FF",
                   iconStyle: .glass, wallStyle: .waves, chargeStyle: .liquid, font: .rounded, isDark: true,
                   tags: ["Dark", "Cool"]),
        PlugdTheme(id: "monoNoir", name: "Mono Noir", vibe: "Pure black, pure white",
                   palette: ["000000", "0E0E0E", "2A2A2A", "FFFFFF"], accentHex: "FFFFFF", glyphHex: "FFFFFF",
                   iconStyle: .mono, wallStyle: .grid, chargeStyle: .digits, font: .standard, isDark: true,
                   tags: ["Dark", "Minimal"]),
        PlugdTheme(id: "paperWhite", name: "Paper White", vibe: "Ink on warm paper",
                   palette: ["FAF8F2", "EFECE3", "D6D1C2", "1C1C1C"], accentHex: "1C1C1C", glyphHex: "1C1C1C",
                   iconStyle: .outline, wallStyle: .minimal, chargeStyle: .digits, font: .serif, isDark: false,
                   tags: ["Light", "Minimal"]),
        PlugdTheme(id: "vaporwave", name: "Vaporwave", vibe: "Purple haze, hot pink signs",
                   palette: ["1E1147", "FF71CE", "01CDFE", "B967FF"], accentHex: "FF71CE", glyphHex: "01CDFE",
                   iconStyle: .neon, wallStyle: .grid, chargeStyle: .bars, font: .mono, isDark: true,
                   tags: ["Dark", "Neon"]),
        PlugdTheme(id: "ember", name: "Ember", vibe: "Red heat, low light",
                   palette: ["120704", "4A1004", "D7263D", "F46036"], accentHex: "FF5A36", glyphHex: "FFD3C4",
                   iconStyle: .gradient, wallStyle: .aurora, chargeStyle: .bars, font: .rounded, isDark: true,
                   tags: ["Dark", "Warm"]),
        PlugdTheme(id: "borealis", name: "Borealis", vibe: "Northern lights over ice",
                   palette: ["020617", "0F766E", "22C55E", "A78BFA"], accentHex: "5EEAD4", glyphHex: "E0FFF8",
                   iconStyle: .glass, wallStyle: .aurora, chargeStyle: .rings, font: .rounded, isDark: true,
                   tags: ["Dark", "Cool"]),
        PlugdTheme(id: "lavenderHaze", name: "Lavender Haze", vibe: "Lilac fog, soft violet",
                   palette: ["F5F0FF", "DCCFFF", "A78BFA", "5B21B6"], accentHex: "7C3AED", glyphHex: "5B21B6",
                   iconStyle: .soft, wallStyle: .mesh, chargeStyle: .orb, font: .rounded, isDark: false,
                   tags: ["Light", "Soft", "Cool"]),
        PlugdTheme(id: "goldRush", name: "Gold Rush", vibe: "Golden dunes, brushed gold",
                   palette: ["16110B", "3A2C1C", "C99A5B", "F3DFB4"], accentHex: "E2B66A", glyphHex: "F7E7A1",
                   iconStyle: .outline, wallStyle: .dusk, chargeStyle: .rings, font: .serif, isDark: true,
                   tags: ["Dark", "Warm", "Minimal"]),
        PlugdTheme(id: "forest", name: "Forest", vibe: "Moss, pine and fog",
                   palette: ["0B1A12", "1F3D2B", "3E7C59", "C7E8B5"], accentHex: "8FD18A", glyphHex: "DDF5D2",
                   iconStyle: .soft, wallStyle: .waves, chargeStyle: .liquid, font: .rounded, isDark: true,
                   tags: ["Dark", "Soft"]),
        PlugdTheme(id: "candyPop", name: "Candy Pop", vibe: "Bubblegum and sky blue",
                   palette: ["FFF0F5", "FFB3C6", "8AC6FF", "FFD166"], accentHex: "E0306E", glyphHex: "FFFFFF",
                   iconStyle: .gradient, wallStyle: .orbs, chargeStyle: .bars, font: .rounded, isDark: false,
                   tags: ["Light", "Warm"]),
        PlugdTheme(id: "cyberRed", name: "Cyber Red", vibe: "Black glass, red signal",
                   palette: ["080808", "260006", "FF003C", "FF6B6B"], accentHex: "FF003C", glyphHex: "FF2D55",
                   iconStyle: .neon, wallStyle: .grid, chargeStyle: .liquid, font: .mono, isDark: true,
                   tags: ["Dark", "Neon"]),
        PlugdTheme(id: "arctic", name: "Arctic", vibe: "Ice blue, clean air",
                   palette: ["EEF7FF", "C4E4FF", "7CC4FF", "1D6FD6"], accentHex: "2C7BE5", glyphHex: "1D6FD6",
                   iconStyle: .glass, wallStyle: .mesh, chargeStyle: .rings, font: .standard, isDark: false,
                   tags: ["Light", "Cool", "Minimal"]),
        PlugdTheme(id: "espresso", name: "Espresso", vibe: "Dark roast, cream foam",
                   palette: ["17100B", "3C2A21", "8B5E3C", "E8CFAF"], accentHex: "D4A373", glyphHex: "F2E2CB",
                   iconStyle: .soft, wallStyle: .dusk, chargeStyle: .digits, font: .serif, isDark: true,
                   tags: ["Dark", "Warm"]),
    ]

    static var fallback: PlugdTheme { gallery[0] }

    static func theme(id: String, custom: [PlugdTheme] = []) -> PlugdTheme {
        custom.first { $0.id == id } ?? all.first { $0.id == id } ?? fallback
    }

    static let filters = ["All", "Christmas", "Winter", "Nature", "Space", "City", "Seasonal", "Gaming", "Comic", "Memes", "Art", "Open source", "Dark", "Light", "Neon", "Soft", "Warm", "Cool", "Minimal"]
}

// MARK: - Color helpers

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r = Double((v >> 16) & 0xFF) / 255
        let g = Double((v >> 8) & 0xFF) / 255
        let b = Double(v & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }

    var hexString: String {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        let ri = Int((min(max(r, 0), 1) * 255).rounded())
        let gi = Int((min(max(g, 0), 1) * 255).rounded())
        let bi = Int((min(max(b, 0), 1) * 255).rounded())
        return String(format: "%02X%02X%02X", ri, gi, bi)
    }

    /// Rough brightness 0...1, used to pick readable text.
    var luminance: Double {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return Double(0.2126 * r + 0.7152 * g + 0.0722 * b)
    }
}

extension PlugdTheme {
    /// Same theme with light text, for controls drawn over dark glass.
    var forcedDark: PlugdTheme { var t = self; t.isDark = true; return t }
}

// MARK: - Share codes

enum ThemeShareError: LocalizedError {
    case brokenLink, localPhotos, missingBundledArt

    var errorDescription: String? {
        switch self {
        case .brokenLink: return "That theme link is broken."
        case .localPhotos: return "This link doesn't include the original photos. Photo themes stay on the device that created them."
        case .missingBundledArt: return "Some of this theme's artwork isn't installed. Update Plugd and try the link again."
        }
    }
}

extension PlugdTheme {
    private var hasLocalShareArt: Bool {
        appearanceID.hasPrefix("photo-") || (photos ?? []).contains { !$0.hasPrefix("b:") }
    }

    /// Shares a theme's recipe, not photos or cutouts stored only on this device.
    var shareURL: URL? {
        guard !hasLocalShareArt, let data = try? JSONEncoder().encode(self) else { return nil }
        let code = data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        return URL(string: "plugd://theme?d=\(code)")
    }

    static func fromShareURL(_ url: URL) throws -> PlugdTheme {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
              comps.scheme == "plugd", comps.host == "theme",
              var code = comps.queryItems?.first(where: { $0.name == "d" })?.value else { throw ThemeShareError.brokenLink }
        code = code.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while code.count % 4 != 0 { code += "=" }
        guard let data = Data(base64Encoded: code), var t = try? JSONDecoder().decode(PlugdTheme.self, from: data),
              t.palette.count == 4 else { throw ThemeShareError.brokenLink }
        guard !t.hasLocalShareArt else { throw ThemeShareError.localPhotos }
        let appearanceID = t.appearanceID
        guard !appearanceID.isEmpty, appearanceID.utf8.count <= 128,
              appearanceID.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 })
        else { throw ThemeShareError.brokenLink }
        // Require every claimed bundled image and source theme to be available; don't silently substitute other art.
        guard (t.photos ?? []).allSatisfy({ !$0.contains("/") && !$0.contains("..") && PhotoBank.url($0) != nil }),
              [t.iconsFrom, t.objectsFrom].compactMap({ $0 }).allSatisfy({ id in ThemeLibrary.all.contains { $0.id == id } })
        else { throw ThemeShareError.missingBundledArt }

        // A stock theme's packs and cutouts are keyed by its original ID.
        let stockID = ThemeLibrary.all.first { $0.id == appearanceID }?.id
        t.iconsFrom = t.iconsFrom ?? stockID
        t.objectsFrom = t.objectsFrom ?? stockID
        t.sharedAppearanceID = appearanceID
        t.id = "custom-" + UUID().uuidString.lowercased()
        t.isCustom = true
        if !t.tags.contains("Mine") { t.tags.append("Mine") }
        return t
    }
}
