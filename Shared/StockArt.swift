import SwiftUI
import UIKit

/// Real art that ships inside the app: theme wallpapers (AI-made and photos) and 3D icon art
/// (Microsoft Fluent Emoji 3D, MIT license). The widget extension reads it from the app around it.
enum StockArt {
    /// True inside the widget extension, which has a ~30 MB memory limit for every Plugd widget together.
    static let inWidget = Bundle.main.bundleURL.pathExtension == "appex"

    static let bundle: Bundle = {
        let u = Bundle.main.bundleURL
        if u.pathExtension == "appex", let b = Bundle(url: u.deletingLastPathComponent().deletingLastPathComponent()) { return b }
        return .main
    }()

    /// Theme id -> photo names, like "b:northPole", "b:northPole_1". First is the wallpaper.
    static let themePhotos: [String: [String]] = {
        let urls = bundle.urls(forResourcesWithExtension: "jpg", subdirectory: "Photos") ?? []
        var out: [String: [String]] = [:]
        for u in urls {
            let name = u.deletingPathExtension().lastPathComponent
            let id = name.split(separator: "_").first.map(String.init) ?? name
            out[id, default: []].append(name)
        }
        return out.mapValues { $0.sorted().map { "b:" + $0 } }
    }()

    /// The downloaded full-size copy when there is one (an empty file means "none better"), else the bundled photo.
    static func photoURL(_ name: String) -> URL? {
        if let full = fullURL(name), let n = (try? full.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, n > 0 { return full }
        return bundle.url(forResource: name, withExtension: "jpg", subdirectory: "Photos")
    }

    /// A bundled cutout, like "arcade_c16". Byte-identical copies ship once; aliases.json maps the rest (tools/optimize_assets.py).
    static func cutoutURL(_ key: String) -> URL? {
        bundle.url(forResource: key, withExtension: "webp", subdirectory: "Cutouts")
            ?? cutoutAliases[key].flatMap { bundle.url(forResource: $0, withExtension: "webp", subdirectory: "Cutouts") }
    }

    private static let cutoutAliases: [String: String] = {
        guard let u = bundle.url(forResource: "aliases", withExtension: "json", subdirectory: "Cutouts"),
              let d = try? Data(contentsOf: u) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: d)) ?? [:]
    }()

    // MARK: Photo credits and full-size downloads

    struct Credit: Decodable { let title: String?; let author: String?; let license: String?; let license_url: String?; let source_page: String?; let full: String? }

    /// Photo name -> where it came from. Many photos are CC BY, so the app lists these in Settings.
    static let credits: [String: Credit] = {
        guard let u = bundle.url(forResource: "credits", withExtension: "json", subdirectory: "Photos"),
              let d = try? Data(contentsOf: u) else { return [:] }
        return (try? JSONDecoder().decode([String: Credit].self, from: d)) ?? [:]
    }()

    /// The app ships small wallpapers to stay light. The full-size photo downloads once, when a theme is used.
    private static func fullURL(_ name: String) -> URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("FullPhotos3/\(name).jpg")  // 3: drops full copies of wallpapers replaced since (Golden Hour, Catppuccin Latte)
    }

    static func prefetchFull(_ theme: PlugdTheme) {
        for p in theme.wallPhotos where p.hasPrefix("b:") {
            let name = String(p.dropFirst(2))
            guard let dst = fullURL(name), !FileManager.default.fileExists(atPath: dst.path),
                  let src = credits[name]?.full, let url = URL(string: src) else { continue }
            var req = URLRequest(url: url, timeoutInterval: 30)
            req.setValue("Plugd/0.5 (personal iPhone app)", forHTTPHeaderField: "User-Agent")
            URLSession.shared.dataTask(with: req) { data, resp, _ in
                guard let data, (resp as? HTTPURLResponse)?.statusCode == 200 else { return }
                try? FileManager.default.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
                // Only ever an upgrade: taller than the bundled portrait and the same shape, so the curated crop stays.
                let bundled = StockArt.bundle.url(forResource: name, withExtension: "jpg", subdirectory: "Photos")
                    .flatMap { UIImage(contentsOfFile: $0.path)?.size } ?? .zero
                // Decodes straight to tall-phone-screen size at 3x (2796 px), never the whole camera-size bitmap.
                guard let img = PhotoBank.thumbnail(data, maxSide: 2796), bundled.height > 0,
                      img.size.height > bundled.height * 1.2,
                      abs(img.size.width / img.size.height - bundled.width / bundled.height) < 0.08 else {
                    // An empty file marks "no better copy" so it isn't downloaded again; photoURL() then uses the bundled one.
                    try? Data().write(to: dst, options: .atomic)
                    return
                }
                guard let jpg = img.jpegData(compressionQuality: 0.82) else { return }
                try? jpg.write(to: dst, options: .atomic)
            }.resume()
        }
    }

    /// Gives a built-in theme its real wallpaper and 3D icons.
    static func dress(_ t: PlugdTheme) -> PlugdTheme {
        var t = t
        // Real-photo icons are the default wherever the theme has a photo pack; the hand-built material pack stays one tap away.
        let hasPhotoPack = hasPack("\(t.id)_p") || bundle.url(forResource: "instagram", withExtension: "jpg", subdirectory: "IconPacks/\(t.id)/p") != nil
        t.iconStyle = hasPhotoPack ? .photo : .theme
        if let p = themePhotos[t.id] { t.photos = p }
        return t
    }

    // MARK: Packed icon packs

    /// One file per icon pack (IconPacks/<theme>.pack and <theme>_p.pack, made by tools/pack_iconpacks.py) instead of
    /// 244 tiny JPEGs: ~40 MB less on the phone. Layout: UInt32 little-endian JSON length, JSON {app: [offset, length]}, JPEGs.
    final class Pack {
        let data: Data
        let base: Int
        let index: [String: [Int]]

        init?(url: URL) {
            guard let d = try? Data(contentsOf: url, options: .alwaysMapped), d.count >= 4 else { return nil }
            let s = d.startIndex
            var n = 0
            for i in 0..<4 { n |= Int(d[s + i]) << (8 * i) }
            guard n > 0, d.count >= 4 + n,
                  let idx = try? JSONDecoder().decode([String: [Int]].self, from: d.subdata(in: (s + 4)..<(s + 4 + n))) else { return nil }
            data = d
            base = s + 4 + n
            index = idx
        }

        /// The app's JPEG, decoded lazily like UIImage(contentsOfFile:). Also finds "pokemongo" for the id "pokémongo".
        func image(_ name: String) -> UIImage? {
            guard let r = index[name] ?? index[name.folding(options: .diacriticInsensitive, locale: nil)], r.count == 2 else { return nil }
            let start = base + r[0]
            let end = start + r[1]
            guard r[0] >= 0, r[1] > 0, end <= data.endIndex else { return nil }
            return UIImage(data: data.subdata(in: start..<end))
        }
    }

    private static let packs = NSCache<NSString, Pack>()

    static func pack(_ name: String) -> Pack? {
        if let p = packs.object(forKey: name as NSString) { return p }
        guard let u = bundle.url(forResource: name, withExtension: "pack", subdirectory: "IconPacks"), let p = Pack(url: u) else { return nil }
        packs.setObject(p, forKey: name as NSString)
        return p
    }

    static func hasPack(_ name: String) -> Bool {
        bundle.url(forResource: name, withExtension: "pack", subdirectory: "IconPacks") != nil
    }

    // MARK: 3D icon art

    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 300
        c.totalCostLimit = (inWidget ? 4 : 24) * 1_048_576
        return c
    }()

    static func icon3D(_ slug: String) -> UIImage? {
        if let i = cache.object(forKey: slug as NSString) { return i }
        guard let u = bundle.url(forResource: slug, withExtension: "png", subdirectory: "Icons3D"),
              let i = PhotoBank.decode(u) else { return nil }
        cache.setObject(i, forKey: slug as NSString, cost: PhotoBank.cost(i))
        return i
    }

    static func icon3D(for app: CatalogAppRef) -> UIImage? {
        icon3D(slug(id: app.id, name: app.name, symbol: app.symbol))
    }

    static func slug(id: String, name: String, symbol: String) -> String {
        if let s = byApp[id] { return s }
        let n = name.lowercased()
        for (word, s) in byWord where n.contains(word) { return s }
        return bySymbol[symbol] ?? "sparkles"
    }

    private static let byApp: [String: String] = [
        "plugd": "high_voltage", "phone": "telephone_receiver", "messages": "speech_balloon", "mail": "envelope",
        "safari": "compass", "camera": "camera", "photos": "sunflower", "settings": "gear", "clock": "alarm_clock",
        "weather": "sun_behind_cloud", "maps": "world_map", "notes": "spiral_notepad", "reminders": "check_mark_button",
        "calendar": "spiral_calendar", "calculator": "abacus", "music": "musical_notes", "appstore": "shopping_bags",
        "wallet": "purse", "health": "red_heart", "facetime": "video_camera", "files": "file_folder", "books": "books",
        "podcasts": "studio_microphone", "tv": "television", "findmy": "round_pushpin", "shortcuts": "magic_wand",
        "chatgpt": "robot", "claude": "sparkles", "gemini": "sparkles", "copilot": "robot", "grok": "robot",
        "discord": "joystick", "roblox": "video_game", "minecraft": "package", "fortnite": "joystick",
        "netflix": "popcorn", "spotify": "headphone", "whatsapp": "telephone_receiver", "x": "bird", "twitter": "bird",
        "reddit": "alien_monster", "pinterest": "pushpin", "amazon": "package", "uber": "taxi", "lyft": "taxi",
        "doordash": "takeout_box", "ubereats": "takeout_box", "grubhub": "takeout_box", "snapchat": "ghost",
        "instagram": "camera_with_flash", "tiktok": "musical_notes", "youtube": "television", "twitch": "joystick",
        "steam": "joystick", "xbox": "video_game", "playstation": "video_game", "cashapp": "dollar_banknote",
        "venmo": "dollar_banknote", "paypal": "money_bag", "duolingo": "owl", "chess": "chess_pawn", "chesscom": "chess_pawn",
        "starbucks": "hot_beverage", "dunkin": "doughnut", "mcdonalds": "french_fries", "kfc": "poultry_leg",
        "chickfila": "poultry_leg", "popeyes": "poultry_leg", "tacobell": "taco", "chipotle": "burrito",
        "subway": "bagel", "subwaysurfers": "kick_scooter", "amongus": "alien_monster", "candycrush": "candy",
        "angrybirds": "bird", "pokemongo": "game_die", "geometrydash": "gem_stone", "clashroyale": "crown",
        "clashofclans": "crown", "brawlstars": "bomb", "genshin": "crystal_ball", "tinder": "fire", "hinge": "sparkling_heart",
        "bumble": "honeybee", "strava": "running_shoe", "nike": "running_shoe", "airbnb": "house", "booking": "hotel",
        "expedia": "airplane", "googlemaps": "world_map", "waze": "automobile", "gmail": "envelope", "outlook": "envelope",
        "googledrive": "file_folder", "dropbox": "package", "notion": "memo", "slack": "speech_balloon", "zoom": "video_camera",
        "teams": "busts_in_silhouette", "telegram": "airplane", "signal": "speech_balloon", "messenger": "speech_balloon",
        "facebook": "busts_in_silhouette", "linkedin": "briefcase", "threads": "thought_balloon", "bereal": "camera",
        "capcut": "scissors", "canva": "artist_palette", "lightroom": "camera_with_flash", "procreate": "paintbrush",
        "shazam": "musical_notes", "soundcloud": "cloud", "applemusic": "musical_notes", "kindle": "books",
        "audible": "headphone", "target": "bullseye", "walmart": "shopping_cart", "ebay": "label", "etsy": "yarn",
        "shein": "dress", "temu": "shopping_bags", "nasa": "rocket", "spacex": "rocket", "robinhood": "chart_increasing",
        "coinbase": "coin", "webull": "chart_increasing", "fidelity": "chart_increasing", "chime": "bank",
        "googlephotos": "framed_picture", "translate": "globe_with_meridians", "googletranslate": "globe_with_meridians",
        "compass": "compass", "flashlight": "flashlight", "measure": "straight_ruler", "voicememos": "studio_microphone",
        "journal": "closed_book", "passwords": "key", "magnifier": "magnifying_glass_tilted_left", "translateapple": "globe_with_meridians",
    ]

    private static let byWord: [(String, String)] = [
        ("pizza", "pizza"), ("burger", "hamburger"), ("taco", "taco"), ("chicken", "poultry_leg"), ("wings", "poultry_leg"),
        ("coffee", "hot_beverage"), ("cafe", "hot_beverage"), ("donut", "doughnut"), ("sushi", "sushi"), ("boba", "bubble_tea"),
        ("tea", "teacup_without_handle"), ("ice cream", "ice_cream"), ("cookie", "cookie"), ("bank", "bank"),
        ("airline", "airplane"), ("air", "airplane"), ("hotel", "hotel"), ("bus", "bus"), ("train", "train"), ("rail", "train"),
        ("bike", "bicycle"), ("scooter", "kick_scooter"), ("car", "automobile"), ("ai", "robot"), ("vpn", "locked"),
        ("weather", "sun_behind_cloud"), ("radar", "cloud_with_lightning"), ("sleep", "crescent_moon"), ("pet", "dog_face"),
        ("dog", "dog_face"), ("cat", "cat_face"), ("bird", "bird"), ("owl", "owl"), ("chess", "chess_pawn"), ("dice", "game_die"),
        ("golf", "flag_in_hole"), ("tennis", "tennis"), ("bowling", "bowling"), ("racing", "racing_car"), ("moto", "motorcycle"),
        ("fish", "fishing_pole"), ("ski", "skis"), ("camp", "tent"), ("space", "rocket"), ("star", "star"), ("sky", "milky_way"),
        ("plant", "leaf_fluttering_in_wind"), ("flower", "sunflower"), ("cake", "shortcake"), ("bread", "croissant"), ("bagel", "bagel"),
    ]

    private static let bySymbol: [String: String] = [
        "airplane": "airplane",
        "antenna.radiowaves.left.and.right": "antenna_bars",
        "applelogo": "red_apple",
        "applewatch": "watch",
        "arrow.down.app.fill": "inbox_tray",
        "arrow.left.arrow.right": "counterclockwise_arrows_button",
        "arrow.triangle.2.circlepath": "counterclockwise_arrows_button",
        "arrow.up.right.circle.fill": "outbox_tray",
        "bag.fill": "shopping_bags",
        "baseball.fill": "baseball",
        "basketball.fill": "basketball",
        "bed.double.fill": "bed",
        "bicycle": "bicycle",
        "bird.fill": "bird",
        "bitcoinsign.circle.fill": "coin",
        "bolt.fill": "high_voltage",
        "book.closed.fill": "closed_book",
        "book.fill": "books",
        "briefcase.fill": "briefcase",
        "bubble.left.and.bubble.right.fill": "speech_balloon",
        "bubble.left.fill": "speech_balloon",
        "building.columns.fill": "classical_building",
        "bus.fill": "bus",
        "calendar": "spiral_calendar",
        "camera.aperture": "camera_with_flash",
        "camera.fill": "camera",
        "car.fill": "automobile",
        "cart.fill": "shopping_cart",
        "chart.bar.fill": "bar_chart",
        "chart.line.uptrend.xyaxis": "chart_increasing",
        "chart.pie.fill": "bar_chart",
        "checkmark.circle.fill": "check_mark_button",
        "chevron.left.forwardslash.chevron.right": "laptop",
        "circle.fill": "doughnut",
        "cloud.bolt.fill": "cloud_with_lightning",
        "cloud.sun.fill": "sun_behind_cloud",
        "creditcard.fill": "credit_card",
        "cross.case.fill": "hospital",
        "crown.fill": "crown",
        "cube.fill": "package",
        "cup.and.saucer.fill": "hot_beverage",
        "desktopcomputer": "desktop_computer",
        "divide.circle.fill": "abacus",
        "doc.on.clipboard.fill": "clipboard",
        "doc.richtext.fill": "page_facing_up",
        "doc.text.fill": "memo",
        "doc.viewfinder": "page_with_curl",
        "dollarsign.circle.fill": "money_bag",
        "drop.fill": "droplet",
        "dumbbell.fill": "flexed_biceps",
        "envelope.fill": "envelope",
        "externaldrive.fill": "floppy_disk",
        "face.smiling.fill": "smiling_face_with_smiling_eyes",
        "figure.boxing": "boxing_glove",
        "figure.golf": "flag_in_hole",
        "figure.run": "running_shoe",
        "figure.wrestling": "trophy",
        "film.fill": "film_frames",
        "fish.fill": "tropical_fish",
        "flag.checkered": "chequered_flag",
        "flame.fill": "fire",
        "flashlight.on.fill": "flashlight",
        "folder.fill": "file_folder",
        "football.fill": "american_football",
        "fork.knife": "fork_and_knife_with_plate",
        "function": "abacus",
        "gamecontroller.fill": "video_game",
        "gauge.with.dots.needle.67percent": "stopwatch",
        "gift.fill": "wrapped_gift",
        "globe": "globe_showing_americas",
        "graduationcap.fill": "graduation_cap",
        "guitars.fill": "guitar",
        "hammer.fill": "hammer",
        "headphones": "headphone",
        "heart.fill": "red_heart",
        "hexagon.fill": "honeybee",
        "hockey.puck.fill": "ice_hockey",
        "hourglass": "hourglass_done",
        "house.fill": "house",
        "key.fill": "key",
        "keyboard.fill": "keyboard",
        "leaf.fill": "leaf_fluttering_in_wind",
        "level.fill": "triangular_ruler",
        "lightbulb.fill": "light_bulb",
        "list.bullet": "clipboard",
        "location.fill": "round_pushpin",
        "lock.shield.fill": "locked",
        "map.fill": "world_map",
        "message.fill": "speech_balloon",
        "mic.fill": "studio_microphone",
        "moon.fill": "crescent_moon",
        "moon.stars.fill": "milky_way",
        "mountain.2.fill": "mountain",
        "music.mic": "microphone",
        "music.note": "musical_notes",
        "network": "globe_with_meridians",
        "newspaper.fill": "newspaper",
        "paintbrush.fill": "paintbrush",
        "paintpalette.fill": "artist_palette",
        "parkingsign.circle.fill": "p_button",
        "pawprint.fill": "paw_prints",
        "pencil": "pencil",
        "person.2.fill": "people_hugging",
        "person.3.fill": "busts_in_silhouette",
        "phone.fill": "telephone_receiver",
        "pianokeys": "musical_keyboard",
        "pills.fill": "pill",
        "pin.fill": "pushpin",
        "play.rectangle.fill": "clapper_board",
        "play.tv.fill": "television",
        "plus.forwardslash.minus": "abacus",
        "popcorn.fill": "popcorn",
        "powerplug.fill": "electric_plug",
        "qrcode": "mobile_phone",
        "qrcode.viewfinder": "magnifying_glass_tilted_left",
        "questionmark.bubble.fill": "red_question_mark",
        "questionmark.circle.fill": "red_question_mark",
        "radio.fill": "radio",
        "rectangle.on.rectangle": "framed_picture",
        "rectangle.stack.fill": "card_index_dividers",
        "ruler.fill": "straight_ruler",
        "scissors": "scissors",
        "scope": "bullseye",
        "scribble": "snake",
        "shield.fill": "shield",
        "shippingbox.fill": "package",
        "signature": "fountain_pen",
        "snowflake": "snowflake",
        "soccerball": "soccer_ball",
        "sparkles": "sparkles",
        "speaker.wave.2.fill": "speaker_high_volume",
        "speedometer": "stopwatch",
        "sportscourt.fill": "sports_medal",
        "square.grid.2x2.fill": "puzzle_piece",
        "square.grid.3x3.fill": "input_numbers",
        "star.fill": "star",
        "storefront.fill": "convenience_store",
        "suit.spade.fill": "spade_suit",
        "sun.max.fill": "sun",
        "swift": "bird",
        "tablecells.fill": "spiral_notepad",
        "tag.fill": "label",
        "takeoutbag.and.cup.and.straw.fill": "takeout_box",
        "target": "bullseye",
        "terminal.fill": "laptop",
        "textformat": "input_latin_letters",
        "thermometer.medium": "thermometer",
        "ticket.fill": "ticket",
        "triangle.fill": "gem_stone",
        "trophy.fill": "trophy",
        "tshirt.fill": "running_shirt",
        "tv.fill": "television",
        "video.fill": "video_camera",
        "wallet.pass.fill": "purse",
        "wand.and.stars": "magic_wand",
        "water.waves": "water_wave",
        "waveform": "control_knobs",
        "wifi": "satellite_antenna",
        "wind": "wind_face",
        "wrench.and.screwdriver.fill": "hammer_and_wrench",
    ]
}

/// Just what 3D art lookup needs, so the widget extension doesn't need the app catalog.
protocol CatalogAppRef {
    var id: String { get }
    var name: String { get }
    var symbol: String { get }
}
