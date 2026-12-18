import SwiftUI

/// Apps shown on preview home screens.
@MainActor
enum PreviewApps {
    static var list: [CatalogApp] {
        let picked = IconStore.shared.selectedApps
        if picked.count >= 20 { return Array(picked.prefix(24)) }
        let pop = AppCatalog.all.filter { $0.popular }
        return Array((picked + pop.filter { p in !picked.contains(where: { $0.id == p.id }) }).prefix(24))
    }

    private static let dockNames = ["Phone", "Safari", "Messages", "Music"]
    private static let gridNames = ["Instagram", "TikTok", "Snapchat", "YouTube", "WhatsApp", "Spotify", "Discord", "Netflix",
                                    "Photos", "Camera", "Pinterest", "Reddit", "X", "Roblox", "Gmail", "Maps",
                                    "Twitch", "Uber", "Venmo", "Settings", "Chrome", "Duolingo", "Weather", "Notes"]
    private static func named(_ n: [String]) -> [CatalogApp] { n.compactMap { name in AppCatalog.all.first { $0.name == name } } }

    /// Home screen apps: what you picked, else a popular mix like a real phone.
    static var grid: [CatalogApp] {
        let picked = IconStore.shared.selectedApps.filter { !dockNames.contains($0.name) }
        if picked.count >= 16 { return Array(picked.prefix(20)) }
        let base = named(gridNames)
        return Array((picked + base.filter { b in !picked.contains(where: { $0.id == b.id }) }).prefix(20))
    }
    static var dock: [CatalogApp] { named(dockNames) }
}

/// The time the way iOS shows it on the Home and Lock Screen: no AM/PM, no leading zero on a 12-hour clock.
enum MockClock {
    static func time(_ d: Date = Date()) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("jmm")
        f.amSymbol = ""
        f.pmSymbol = ""
        return f.string(from: d).trimmingCharacters(in: .whitespaces)
    }
}

/// Widgets a theme puts on the home screen, drawn at any size.
struct ThemeWidgetView: View {
    enum Kind { case art, battery, date, wide }
    let theme: PlugdTheme
    let kind: Kind
    var level: Double = 0.64

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let r = min(w, h) * 0.22
            if kind == .art || kind == .wide, let cut = Cutouts.image(theme, kind == .art ? 1 : 2) {
                // Frameless object floating on the wallpaper, like a sticker.
                Image(uiImage: cut).resizable().interpolation(.high).scaledToFit()
                    .frame(width: w, height: h)
                    .shadow(color: .black.opacity(0.35), radius: min(w, h) * 0.04, y: min(w, h) * 0.02)
            } else {
            ZStack {
                switch kind {
                case .art:
                    if let img = theme.widgetPhoto(0) { PhotoArt(image: img, theme: theme, variant: theme.widgetPhotos.count > 0 || (theme.photos?.count ?? 0) > 1 ? 0 : 1) } else { ThemeArt(theme: theme, variant: 2) }
                case .wide:
                    ZStack(alignment: .leading) {
                        if let img = theme.widgetPhoto(1) { PhotoArt(image: img, theme: theme, variant: theme.widgetPhotos.count > 1 || (theme.photos?.count ?? 0) > 2 ? 0 : 2) } else { ThemeArt(theme: theme, variant: 3) }
                        LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                        VStack(alignment: .leading, spacing: h * 0.02) {
                            Text(Date().formatted(.dateTime.weekday(.wide)).uppercased())
                                .font(.system(size: h * 0.1, weight: .heavy, design: theme.fontDesign)).foregroundStyle(theme.accent)
                            Text(MockClock.time())
                                .font(.system(size: h * 0.36, weight: .bold, design: theme.fontDesign)).foregroundStyle(.white)
                                .minimumScaleFactor(0.5).lineLimit(1)
                            HStack(spacing: h * 0.04) {
                                Image(systemName: "bolt.fill")
                                Text("\(Int(level * 100))%")
                            }
                            .font(.system(size: h * 0.1, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
                        }
                        .padding(.leading, w * 0.07)
                    }
                case .battery:
                    theme.c0.opacity(0.82)
                    BatterySmallFace(theme: theme, level: level, charging: true, fullText: "Full in 34 min")
                        .frame(width: 158, height: 158).scaleEffect(w / 186)
                case .date:
                    theme.c0.opacity(0.82)
                    DateFace(theme: theme, date: Date())
                        .frame(width: 158, height: 158).scaleEffect(w / 186)
                }
            }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
            }
        }
    }
}

/// A widget on a themed home screen. Photo widgets always use the theme's widget photos, never the wallpaper.
enum HomeWidget {
    case photo(Int), photoClock(Int), photoDate(Int), battery(Int), large(Int), quote(Int)
    /// Floating real-photo object (1) or its second look (3), drawn without a frame. `tile` is the art tile with type.
    case object(Int), tile
    /// A real-object accessory widget (window, TV, snow globe...), drawn as the widget itself.
    case acc(Accessory)
}

/// The accessory widgets a preview home screen can show.
enum Accessory {
    case window, tv, globe, jar, checklist, camera, note, alarm, record, garland, weatherWide, neon, lava, advent, handheld, fish, plant, candle
}

/// Where widgets sit on the 4 x 6 icon grid. Icons fill the free cells in reading order.
struct HomeLayout {
    struct Slot { var widget: HomeWidget; var col: Int; var row: Int; var w: Int; var h: Int }
    var slots: [Slot]

    private static func S(_ w: HomeWidget, _ c: Int, _ r: Int, _ ww: Int = 2, _ hh: Int = 2) -> Slot { Slot(widget: w, col: c, row: r, w: ww, h: hh) }

    /// Where accessory widgets can sit, like real iOS home screens: a small widget takes 2 x 2 icon cells, a medium one 4 x 2.
    /// The widget in each spot is filled in per theme.
    private static let spots: [[Slot]] = [
        [S(.tile, 0, 0), S(.tile, 2, 2), S(.tile, 0, 4)],        // zigzag
        [S(.tile, 2, 0), S(.tile, 0, 2), S(.tile, 2, 4)],        // zigzag, mirrored
        [S(.tile, 0, 0, 4), S(.tile, 0, 4), S(.tile, 2, 4)],     // wide on top, pair at the bottom
        [S(.tile, 2, 0), S(.tile, 0, 2, 4), S(.tile, 0, 4)],     // wide in the middle
        [S(.tile, 0, 0), S(.tile, 2, 0), S(.tile, 0, 4, 4)],     // pair on top, wide at the bottom
        [S(.tile, 0, 0, 4), S(.tile, 2, 2)],                     // wide on top, icons below
        [S(.tile, 0, 0), S(.tile, 0, 2), S(.tile, 2, 4)],        // left stack
        [S(.tile, 2, 0), S(.tile, 2, 2), S(.tile, 0, 4, 4)],     // right stack, wide at the bottom
        [S(.tile, 0, 2, 4), S(.tile, 0, 4)],                     // icons first, widgets lower down
        [S(.tile, 0, 0), S(.tile, 2, 4)],                        // light: two small, lots of icons
    ]

    private static let accessories: [Accessory] = [.window, .tv, .globe, .jar, .checklist, .camera, .note, .alarm, .record, .garland,
                                                   .weatherWide, .neon, .lava, .advent, .handheld, .fish, .plant, .candle]
    /// These only look right as medium (4 x 2) widgets.
    private static let wide: Set<Accessory> = [.weatherWide, .garland, .neon, .advent, .record]
    private static let christmasWords = ["christmas", "xmas", "santa", "advent", "north"]
    /// Theme words that call for an object, checked as whole words (or the start of the theme id).
    private static let affinity: [([String], [Accessory])] = [
        (["ocean", "sea", "beach", "koi", "pond", "water", "lake", "pool", "jellyfish", "aqua"], [.fish]),
        (["forest", "rainforest", "garden", "bloom", "cherry", "sakura", "evergreen", "pine", "leaves", "matcha", "tulips", "everforest"], [.plant]),
        (christmasWords, [.advent, .globe, .garland, .candle]),
        (["winter", "snow", "frost", "frostbite", "ski", "alpine"], [.window, .globe, .weatherWide]),
        (["gaming", "game", "pixel", "arcade", "block", "brainrot", "memes"], [.handheld, .tv]),
        (["neon", "city", "tokyo", "synthwave", "trails", "streets"], [.neon, .lava]),
        (["space", "stars", "galaxy", "milky", "star"], [.alarm, .window]),
        (["cozy", "cabin", "fire", "campfire", "cocoa", "lodge", "sparks"], [.candle, .record]),
        // Not "art": it is a category tag on every game and meme theme, and pulled stationery into all of them.
        (["comic", "sketch", "sketchbook", "doodles", "chalk", "paper"], [.note, .checklist, .camera]),
    ]

    /// Hand-picked spots (index into `spots`) and objects, in slot order, for themes the word match got wrong
    /// (a fish tank in a thunderstorm, a snow window on a volcano). docs/theme-audit.md, Round 2.
    private static let ownSpot: [String: Int] = [
        "thunder": 4,
        "carbon": 3,
        "catppuccin": 9,
        "gruvbox": 2,
        "volcano": 9,
        "milkyWay": 8,
        "citySnow": 5,
        "monoNoir": 8,
        "cherryBlossom": 7,
        "lavenderHaze": 4,
        "lavaLamp": 2,
        "oceanDeep": 1,
        "ember": 0,
        "goldRush": 7,
        "borealis": 4,
        "sunsetDrive": 3,
        "tropical": 5,
        "goldenHour": 0,
        "haunt": 4,
        "dracula": 3,
        "villainHour": 2,
        "auraFarm": 4,
        "rainyDay": 2,
        "rosePineDawn": 2,
        "synthwave84": 7,
        "lightTrails": 4,
        "heroSplash": 4,
    ]
    private static let ownItems: [String: [Accessory]] = [
        "thunder": [.alarm, .tv, .weatherWide],
        "carbon": [.alarm, .record, .jar],
        "catppuccin": [.candle, .lava],
        "gruvbox": [.record, .candle, .plant],
        "volcano": [.lava, .tv],
        "milkyWay": [.garland, .alarm],
        "citySnow": [.garland, .globe],
        "monoNoir": [.record, .camera],
        "cherryBlossom": [.plant, .camera, .garland],
        "lavenderHaze": [.plant, .camera, .garland],
        "lavaLamp": [.record, .lava, .candle],
        "oceanDeep": [.fish, .jar, .camera],
        "ember": [.candle, .jar, .alarm],
        "goldRush": [.jar, .alarm, .weatherWide],
        "borealis": [.globe, .alarm, .weatherWide],
        "sunsetDrive": [.camera, .weatherWide, .jar],
        "tropical": [.garland, .fish],
        "goldenHour": [.camera, .candle, .alarm],
        "haunt": [.candle, .tv, .weatherWide],
        "dracula": [.candle, .neon, .alarm],
        "villainHour": [.weatherWide, .tv, .lava],
        "auraFarm": [.alarm, .jar, .neon],
        "rainyDay": [.weatherWide, .candle, .alarm],
        "rosePineDawn": [.weatherWide, .plant, .camera],
        "synthwave84": [.lava, .tv, .neon],
        "lightTrails": [.camera, .tv, .neon],
        "heroSplash": [.tv, .camera, .neon],
    ]

    /// What the weather window shows in a theme: snow only on winter themes, storms and fog where the photo has them,
    /// heat on desert and lava themes, a night sky on space themes.
    static func weather(_ t: PlugdTheme, winter: Bool) -> (temp: Int, sky: Sky, day: Bool) {
        let night = t.wallStyle == .stars || t.tags.contains("Space")
        switch t.id {
        case "thunder", "villainHour": return (58, .storm, true)
        case "rainyDay", "rainforest", "tokyoNeon", "tokyoNight", "lightTrails": return (54, .rain, !t.isDark)
        case "haunt", "forest", "solarized", "rosePineDawn": return (49, .fog, true)
        case "volcano", "desertNight", "goldRush", "tropical", "poolDay": return (91, .clear, !night)
        default: break
        }
        let wintry = t.wallStyle == .snow || t.tags.contains("Winter") || t.tags.contains("Christmas")
        if wintry { return winter ? (31, .snow, !night) : (38, .cloudy, !night) }
        return (winter ? 44 : 72, winter ? Sky.cloudy : Sky.clear, !night)
    }

    /// An accessory home screen built from the theme's own words: its spots and objects differ from theme to theme.
    private static func accessoryLayout(_ t: PlugdTheme, hash h: Int) -> HomeLayout {
        if let k = ownSpot[t.id], let items = ownItems[t.id], k < spots.count, spots[k].count == items.count {
            var slots: [Slot] = []
            for (spot, a) in zip(spots[k], items) {
                var s = spot
                s.widget = .acc(a)
                slots.append(s)
            }
            return HomeLayout(slots: slots)
        }
        let key = ([t.name, t.vibe] + t.tags).joined(separator: " ").lowercased()
        let words = Set(key.split { !$0.isLetter }.map(String.init))
        let id = t.id.lowercased()
        func has(_ list: [String]) -> Bool { list.contains { words.contains($0) || id.hasPrefix($0) } }
        func rot(_ a: [Accessory], _ k: Int) -> [Accessory] {
            guard !a.isEmpty else { return a }
            let i = k % a.count
            return Array(a[i...]) + Array(a[..<i])
        }
        var liked: [Accessory] = []
        for (keys, items) in affinity where has(keys) {
            for a in items where !liked.contains(a) { liked.append(a) }
        }
        let christmas = has(christmasWords)
        // The advent calendar is a Christmas thing only.
        let rest = accessories.filter { !liked.contains($0) && (christmas || $0 != .advent) }
        // Small and medium picks turn on different bits of the hash, so themes that like the same objects still differ.
        let smalls = rot(liked.filter { !wide.contains($0) }, h >> 1) + rot(rest.filter { !wide.contains($0) }, h >> 5)
        let mediums = rot(liked.filter { wide.contains($0) }, h >> 2) + rot(rest.filter { wide.contains($0) }, h >> 6)
        // A theme whose own object is a medium widget (neon sign, advent calendar...) gets a layout with a medium spot.
        let wantsWide = liked.contains { wide.contains($0) }
        let shapes = wantsWide ? spots.filter { shape in shape.contains { $0.w == 4 } } : spots
        var used: [Accessory] = []
        let slots = shapes[h % shapes.count].map { spot -> Slot in
            let isWide = spot.w == 4
            let a: Accessory = (isWide ? mediums : smalls).first { !used.contains($0) } ?? (isWide ? .weatherWide : .window)
            used.append(a)
            var s = spot
            s.widget = .acc(a)
            return s
        }
        return HomeLayout(slots: slots)
    }

    static let all: [HomeLayout] = [
        // 0 zigzag: photo left, photo right, photo left (WallPics style)
        HomeLayout(slots: [.init(widget: .photo(0), col: 0, row: 0, w: 2, h: 2), .init(widget: .photoDate(1), col: 2, row: 2, w: 2, h: 2), .init(widget: .photo(2), col: 0, row: 4, w: 2, h: 2)]),
        // 1 hero: wide photo clock on top, battery + photo at the bottom
        HomeLayout(slots: [.init(widget: .photoClock(0), col: 0, row: 0, w: 4, h: 2), .init(widget: .photo(1), col: 0, row: 4, w: 2, h: 2), .init(widget: .battery(2), col: 2, row: 4, w: 2, h: 2)]),
        // 2 big bottom: icons on top, one large photo below
        HomeLayout(slots: [.init(widget: .large(0), col: 0, row: 2, w: 4, h: 4)]),
        // 3 twins: two photos on top, wide photo date at the bottom
        HomeLayout(slots: [.init(widget: .photo(0), col: 0, row: 0, w: 2, h: 2), .init(widget: .photoClock(1), col: 2, row: 0, w: 2, h: 2), .init(widget: .quote(2), col: 0, row: 4, w: 4, h: 2)]),
        // 4 side stack: right column of widgets
        HomeLayout(slots: [.init(widget: .photoClock(0), col: 2, row: 0, w: 2, h: 2), .init(widget: .photo(1), col: 2, row: 2, w: 2, h: 2), .init(widget: .battery(2), col: 0, row: 4, w: 2, h: 2)]),
        // 5 framed: wide photo top, wide photo bottom
        HomeLayout(slots: [.init(widget: .photo(0), col: 0, row: 0, w: 4, h: 2), .init(widget: .photoDate(1), col: 0, row: 4, w: 4, h: 2)]),
        // 6 floating: real object top right, wide art tile, icons below
        HomeLayout(slots: [.init(widget: .object(1), col: 2, row: 0, w: 2, h: 2), .init(widget: .tile, col: 0, row: 2, w: 4, h: 2)]),
        // 7 floating low: art tile on top, second look bottom left, battery bottom right
        HomeLayout(slots: [.init(widget: .tile, col: 0, row: 0, w: 4, h: 2), .init(widget: .object(3), col: 0, row: 4, w: 2, h: 2), .init(widget: .battery(1), col: 2, row: 4, w: 2, h: 2)]),
    ]

    private static let picks: [String: Int] = [
        "northPole": 0, "candyCane": 3, "silentNight": 2, "twinkle": 0, "evergreen": 1, "citySnow": 4, "skiLodge": 1,
        "tokyoNeon": 4, "brainrot": 3, "blockBuilder": 5, "heroSplash": 3, "milkyWay": 2, "goldRush": 0, "auraFarm": 5,
    ]

    /// Exact gallery names with the iOS size matching each sample slot.
    var widgetGuideNames: [String] {
        slots.map { slot in
            let size = slot.h == 4 ? "Large" : slot.w == 4 ? "Medium" : "Small"
            return "\(galleryWidgetName(for: slot)) (\(size))"
        }
    }

    var usesSecondLookSticker: Bool {
        slots.contains { slot in
            if case .object(3) = slot.widget { return true }
            return false
        }
    }

    private func galleryWidgetName(for slot: Slot) -> String {
        switch slot.widget {
        case .acc(let a):
            switch a {
            case .window, .weatherWide: return "Weather window"
            case .tv: return "Retro TV"
            case .globe: return "Snow globe"
            case .jar: return "Power jar"
            case .checklist: return "Checklist"
            case .camera: return "Instant camera"
            case .note: return "Sticky note"
            case .alarm: return "Alarm clock"
            case .record: return "Record player"
            case .garland: return "Photo garland"
            case .neon: return "Neon sign"
            case .lava: return "Lava lamp"
            case .advent: return "Advent calendar"
            case .handheld: return "Handheld"
            case .fish: return "Fish tank"
            case .plant: return "Plant"
            case .candle: return "Candle battery"
            }
        case .object: return "Sticker"
        case .tile: return "Art tile"
        case .battery: return "Battery"
        case .photoDate where slot.w == 2: return "Date"
        default: return "Theme art"
        }
    }

    static func pick(for t: PlugdTheme) -> HomeLayout {
        // Every theme with the real-object set gets an accessory home screen, a different mix per theme.
        if Cutouts.image(t, 17) != nil, Cutouts.image(t, 21) != nil {
            let h = t.id.unicodeScalars.reduce(11) { ($0 &* 37 &+ Int($1.value)) & 0xffff }
            return accessoryLayout(t, hash: h)
        }
        // Themes with real-photo objects show them off: object + art tile, the WallPics way.
        if Cutouts.image(t, 1) != nil, Cutouts.image(t, 2) != nil {
            let h = t.id.unicodeScalars.reduce(7) { ($0 &* 31 &+ Int($1.value)) & 0xffff }
            return all[h % 3 == 0 ? 7 : 6]
        }
        if let i = picks[t.id] { return all[i] }
        let h = t.id.unicodeScalars.reduce(5) { ($0 &* 33 &+ Int($1.value)) & 0xffff }
        return all[h % 6]
    }
}

/// A themed widget drawn at any size.
struct HomeWidgetView: View {
    /// Accent that stays readable on the dark scrims of photo widgets.
    private var onDark: Color { theme.accent.luminance > 0.35 ? theme.accent : .white.opacity(0.9) }

    let theme: PlugdTheme
    let widget: HomeWidget
    var level: Double = 0.64

    var body: some View {
        GeometryReader { g in
            if case .object(let n) = widget {
                StickerFace(theme: theme, variant: n)
                    .frame(width: g.size.width, height: g.size.height)
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 5)
            } else if case .acc(let a) = widget {
                accessory(a)
                    .frame(width: g.size.width, height: g.size.height)
                    // The neon sign brings its own wall, so it gets the widget's rounded corners.
                    .clipShape(RoundedRectangle(cornerRadius: a == .neon ? min(g.size.width, g.size.height) * 0.2 : 0, style: .continuous))
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 4)
            } else {
                framed(g)
            }
        }
    }

    private func framed(_ g: GeometryProxy) -> some View {
        Group {
            let w = g.size.width, h = g.size.height, m = min(w, h)
            let r = m * 0.2
            ZStack {
                switch widget {
                case .photo(let n):
                    pic(n)
                case .object(let n):
                    pic(n)
                case .acc:
                    pic(0)
                case .tile:
                    if let tile = ArtTileImage(theme: theme) {
                        tile.frame(width: w, height: h).clipped()
                    } else { pic(0) }
                case .photoClock(let n):
                    ZStack(alignment: .bottomLeading) {
                        pic(n)
                        LinearGradient(colors: [.clear, .black.opacity(0.45), .black.opacity(0.8)], startPoint: .top, endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(Date().formatted(.dateTime.weekday(.wide)).uppercased())
                                .font(.system(size: m * 0.1, weight: .heavy, design: theme.fontDesign)).foregroundStyle(onDark)
                            Text(MockClock.time())
                                .font(.system(size: m * 0.3, weight: .bold, design: theme.fontDesign)).foregroundStyle(.white)
                                .minimumScaleFactor(0.5).lineLimit(1)
                        }
                        .padding(m * 0.09)
                    }
                case .photoDate(let n):
                    ZStack(alignment: .topLeading) {
                        pic(n)
                        LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .top, endPoint: .center)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(Date().formatted(.dateTime.month(.abbreviated)).uppercased())
                                .font(.system(size: m * 0.1, weight: .heavy, design: theme.fontDesign)).foregroundStyle(theme.accent)
                            Text(Date().formatted(.dateTime.day()))
                                .font(.system(size: m * 0.34, weight: .bold, design: theme.fontDesign)).foregroundStyle(.white)
                        }
                        .padding(m * 0.09)
                    }
                case .battery(let n):
                    ZStack {
                        pic(n).blur(radius: m * 0.06)
                        (theme.isDark ? Color.black.opacity(0.4) : Color.white.opacity(0.6))
                        BatterySmallFace(theme: theme, level: level, charging: true, fullText: "Full in 34 min")
                            .frame(width: 158, height: 158).scaleEffect(m / 176)
                    }
                case .large(let n):
                    ZStack(alignment: .bottomLeading) {
                        pic(n)
                        LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                                .font(.system(size: m * 0.055, weight: .semibold, design: theme.fontDesign)).foregroundStyle(.white.opacity(0.85))
                            Text(MockClock.time())
                                .font(.system(size: m * 0.2, weight: .bold, design: theme.fontDesign)).foregroundStyle(.white)
                        }
                        .padding(m * 0.07)
                    }
                case .quote(let n):
                    ZStack(alignment: .leading) {
                        pic(n)
                        LinearGradient(colors: [.black.opacity(0.8), .black.opacity(0.25)], startPoint: .leading, endPoint: .trailing)
                        let q = Quotes.pick(for: theme.id)
                        // Author on top as a kicker: no small line under the big text (owner's rule).
                        VStack(alignment: .leading, spacing: m * 0.04) {
                            Text(q.by.uppercased())
                                .font(.system(size: m * 0.065, weight: .heavy, design: theme.fontDesign)).foregroundStyle(onDark)
                                .shadow(color: .black.opacity(0.6), radius: 2)
                            Text("\u{201C}\(q.text)\u{201D}")
                                .font(.system(size: m * 0.13, weight: .bold, design: .serif)).foregroundStyle(.white)
                                .lineLimit(3).minimumScaleFactor(0.55)
                                .shadow(color: .black.opacity(0.6), radius: 3)
                        }
                        .frame(width: w * 0.6, alignment: .leading)
                        .padding(.leading, m * 0.1)
                    }
                }
            }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
        }
    }

    private var winter: Bool { [12, 1, 2].contains(Calendar.current.component(.month, from: .now)) }

    @ViewBuilder private func accessory(_ a: Accessory) -> some View {
        switch a {
        case .window:
            let wx = HomeLayout.weather(theme, winter: winter)
            WeatherWindowFace(theme: theme, temp: wx.temp, sky: wx.sky, isDay: wx.day)
        case .weatherWide:
            let wx = HomeLayout.weather(theme, winter: winter)
            WeatherWindowWideFace(theme: theme, temp: wx.temp, sky: wx.sky, isDay: wx.day)
        case .tv: RetroTVFace(theme: theme)
        case .globe: SnowGlobeFace(theme: theme)
        case .jar: PowerJarFace(theme: theme, level: level, charging: true)
        case .checklist: ChecklistFace(theme: theme)
        case .camera: InstantCameraFace(theme: theme)
        case .note: StickyNoteFace(theme: theme)
        case .alarm: AlarmClockFace(theme: theme, date: .now)
        case .record: RecordPlayerFace(theme: theme)
        case .garland: GarlandFace(theme: theme)
        case .neon: NeonSignFace(theme: theme)
        case .lava: LavaLampFace(theme: theme)
        case .advent: AdventFace(theme: theme)
        case .handheld: HandheldFace(theme: theme, level: 0.8)
        case .fish: FishTankFace(theme: theme)
        case .plant: PlantFace(theme: theme, stage: 4, wateredToday: true)
        case .candle: CandleFace(theme: theme, level: 0.72, charging: true)
        }
    }

    @ViewBuilder private func pic(_ n: Int) -> some View {
        if let img = theme.widgetPhoto(n) {
            GeometryReader { g in
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(width: g.size.width, height: g.size.height).clipped()
            }
        } else {
            ThemeArt(theme: theme, variant: 2 + n)
        }
    }
}

/// A small fake home screen in a theme, on the real 4 x 6 grid with the theme's own widget layout.
struct HomeScreenMock: View {
    let theme: PlugdTheme
    var showWallpaper = true
    var showLabels = true
    var level: Double = 0.64

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let pad = w * 0.06
            let colW = (w - pad * 2) / 4
            let icon = colW * 0.72
            let gapX = colW - icon
            let top = h * 0.075
            let dockH = icon * 1.5
            let rowH = (h - top - dockH - h * 0.05) / 6
            let layout = HomeLayout.pick(for: theme)
            let apps = PreviewApps.grid
            let cells = freeCells(layout)
            let dockY: CGFloat = h - dockH - h * 0.03
            ZStack(alignment: .topLeading) {
                if showWallpaper { ThemeArt(theme: theme) }
                ForEach(Array(layout.slots.enumerated()), id: \.offset) { _, s in
                    HomeWidgetView(theme: theme, widget: s.widget, level: level)
                        .frame(width: CGFloat(s.w) * colW - gapX, height: CGFloat(s.h) * rowH - (rowH - icon))
                        .offset(x: pad + CGFloat(s.col) * colW + gapX / 2, y: top + CGFloat(s.row) * rowH)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { i, c in
                    if i < apps.count {
                        appCell(apps[i], icon: icon, row: c.1, column: c.0)
                            .frame(width: colW)
                            .offset(x: pad + CGFloat(c.0) * colW, y: top + CGFloat(c.1) * rowH)
                    }
                }
                // Dock: a glass shelf with its icons on the same four columns as the grid, like iOS.
                RoundedRectangle(cornerRadius: icon * 0.55, style: .continuous)
                    .fill(.ultraThinMaterial).opacity(0.7)
                    .frame(width: w - pad * 1.4, height: icon * 1.36)
                    .offset(x: pad * 0.7, y: dockY)
                ForEach(Array(PreviewApps.dock.prefix(4).enumerated()), id: \.offset) { i, app in
                    ThemedIcon(app: app, theme: theme, size: icon, custom: IconStore.shared.photos[app.id], monogram: IconStore.shared.saved.monogram)
                        .offset(x: pad + CGFloat(i) * colW + gapX / 2, y: dockY + icon * 0.18)
                }
            }
            .frame(width: w, height: h, alignment: .topLeading)
        }
    }

    private func freeCells(_ l: HomeLayout) -> [(Int, Int)] {
        var used = Set<Int>()
        for s in l.slots { for r in s.row..<(s.row + s.h) { for c in s.col..<(s.col + s.w) { used.insert(r * 4 + c) } } }
        return (0..<24).filter { !used.contains($0) }.map { ($0 % 4, $0 / 4) }
    }

    // Keep dark ink to measured bright cells on these specific built-in wallpapers.
    private func previewLabelInk(row: Int, column: Int) -> Color? {
        switch theme.wallPhotos.first {
        case .some("b:soundings") where row < 2:
            return Color(hex: "101517")
        case .some("b:citrusHour") where row < 2 || row == 4:
            return Color(hex: "1D2513")
        case .some("b:kilnCourt") where row < 2:
            return Color(hex: "3D2926")
        case .some("b:paperWhite") where ((row < 2 || row == 5) && column >= 2)
                                          || ((row == 2 || row == 3) && column < 2),
             .some("b:candyPop") where row < 4 && column < 2,
             .some("b:arctic") where (row < 2 && column >= 2) || row == 2
                                      || ((row == 3 || row == 4) && column < 2),
             .some("b:lavaLamp") where (row == 2 && column == 3) || (row == 3 && column >= 1):
            return Color(hex: "192124")
        default:
            return nil
        }
    }

    private func appCell(_ app: CatalogApp, icon: CGFloat, row: Int, column: Int) -> some View {
        VStack(spacing: icon * 0.08) {
            ThemedIcon(app: app, theme: theme, size: icon, custom: IconStore.shared.photos[app.id], monogram: IconStore.shared.saved.monogram)
            if showLabels {
                let lightWallInk = previewLabelInk(row: row, column: column)
                let chartLabel = theme.wallPhotos.first == "b:soundings" && row >= 4
                Text(app.name)
                    .font(.system(size: max(5, icon * 0.18), weight: .medium))
                    .foregroundStyle(lightWallInk ?? .white)
                    .shadow(color: lightWallInk != nil ? Color.white.opacity(0.85) : .black.opacity(0.75),
                            radius: icon * 0.04, y: icon * 0.01)
                    .shadow(color: lightWallInk != nil ? Color.white.opacity(0.48) : .black.opacity(0.35),
                            radius: icon * 0.1)
                    .lineLimit(1).truncationMode(.tail)
                    .frame(maxWidth: icon * 1.3)
                    .padding(.horizontal, chartLabel ? 3 : 0)
                    .padding(.vertical, chartLabel ? 1 : 0)
                    .background {
                        if chartLabel {
                            Capsule().fill(Color(hex: "192124").opacity(0.88))
                        }
                    }
            }
        }
    }
}

/// Fake Lock Screen laid out like iOS 26: date and big clock up top, Lock Screen widgets under the clock,
/// the charge Live Activity above the flashlight and camera buttons.
struct LockScreenMock: View {
    let theme: PlugdTheme
    var showActivity = true
    var wallpaperVariant: Int? = 0
    private var clock: Color { LockClock.color(theme, wallpaperVariant: wallpaperVariant ?? 0) }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            // The Live Activity is drawn at real phone size (393 pt wide) and scaled, so small previews match a real phone.
            let scale: CGFloat = w / 393
            let activityY: CGFloat = h * 0.83 - 58 * scale
            ZStack(alignment: .top) {
                // Date and clock: keep in step with DepthGuide in WallpapersView.
                VStack(spacing: 0) {
                    Spacer().frame(height: h * 0.08)
                    Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .font(.system(size: w * 0.05, weight: .semibold, design: theme.fontDesign))
                        .foregroundStyle(LockClock.dateColor(theme, wallpaperVariant: wallpaperVariant).opacity(0.9))
                    Text(MockClock.time())
                        .font(.system(size: w * 0.26, weight: LockClock.weight(theme), design: theme.fontDesign))
                        .foregroundStyle(clock)
                        .shadow(color: LockClock.tinted(theme, wallpaperVariant: wallpaperVariant ?? 0) ? Color.white.opacity(0.25) : Color.black.opacity(0.2), radius: 10)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    if showActivity { widgets(w).padding(.top, w * 0.01) }
                    Spacer()
                }
                .frame(width: w, height: h)
                if showActivity {
                    ChargeLockFace(theme: theme, state: ChargeMath.state(level: 0.64, rate: 0.011, charging: true))
                        .background(Color.black.opacity(0.4))
                        // The face's frosted photo is larger than the face; iOS clips a Live Activity to its card.
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .frame(width: 365)
                        .scaleEffect(scale)
                        .position(x: w / 2, y: activityY)
                }
                bottomControls(w)
                    .frame(width: w, height: h, alignment: .bottom)
            }
            .frame(width: w, height: h)
        }
    }

    private var daysToChristmas: Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var c = DateComponents()
        c.month = 12
        c.day = 25
        guard let next = cal.nextDate(after: today.addingTimeInterval(-1), matching: c, matchingPolicy: .nextTime) else { return 0 }
        return max(0, cal.dateComponents([.day], from: today, to: next).day ?? 0)
    }

    /// Plugd's own Lock Screen widgets: the battery ring, and the Christmas countdown near the holidays.
    private func widgets(_ w: CGFloat) -> some View {
        let d: CGFloat = w * 0.15
        let gap: CGFloat = w * 0.03
        return HStack(spacing: gap) {
            ZStack {
                Circle().fill(Color.white.opacity(0.16))
                Circle().trim(from: 0, to: 0.64)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: d * 0.08, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(d * 0.1)
                VStack(spacing: 0) {
                    Image(systemName: "bolt.fill").font(.system(size: d * 0.17, weight: .bold))
                    Text("64").font(.system(size: d * 0.3, weight: .bold, design: .rounded))
                }
            }
            .frame(width: d, height: d)
            if (1...45).contains(daysToChristmas) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("days until Christmas").font(.system(size: d * 0.17, weight: .semibold)).lineLimit(1).opacity(0.85)
                    Text("\(daysToChristmas)").font(.system(size: d * 0.42, weight: .bold, design: .rounded))
                }
                .padding(.horizontal, d * 0.14)
                .frame(width: d * 2 + gap, height: d, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: d * 0.25, style: .continuous).fill(Color.white.opacity(0.16)))
            }
        }
        .foregroundStyle(clock)
    }

    /// Flashlight and camera buttons in the bottom corners, and the home bar.
    private func bottomControls(_ w: CGFloat) -> some View {
        let d: CGFloat = w * 0.13
        return VStack(spacing: w * 0.06) {
            HStack {
                lockButton("flashlight.off.fill", d)
                Spacer()
                lockButton("camera.fill", d)
            }
            .padding(.horizontal, w * 0.12)
            Capsule().fill(Color.white.opacity(0.85))
                .frame(width: w * 0.35, height: max(2, w * 0.012))
                .padding(.bottom, w * 0.02)
        }
    }

    private func lockButton(_ symbol: String, _ d: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.system(size: d * 0.38, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: d, height: d)
            .background(Circle().fill(Color.black.opacity(0.32)))
            .background(Circle().fill(.ultraThinMaterial))
    }
}

/// Lock Screen clock per theme. A white clock vanishes where the photo is bright behind it, so those themes
/// get a deep colour from their own palette (picked by eye over each wallpaper, docs/theme-audit.md Round 2).
/// Phone frame around a preview.
struct PhoneFrame<Content: View>: View {
    var corner: CGFloat = 34
    @ViewBuilder var content: Content
    var body: some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.black.opacity(0.9), lineWidth: corner * 0.18))
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            // Dynamic Island, sized from the phone's width so small previews stay right.
            .overlay(alignment: .top) {
                GeometryReader { g in
                    Capsule().fill(Color.black)
                        .frame(width: g.size.width * 0.3, height: g.size.width * 0.085)
                        .frame(maxWidth: .infinity)
                        .padding(.top, g.size.width * 0.045)
                }
                .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(0.35), radius: 22, y: 12)
    }
}
