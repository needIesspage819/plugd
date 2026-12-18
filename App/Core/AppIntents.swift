import AppIntents
import UIKit
import UniformTypeIdentifiers

enum WallKind: String, AppEnum {
    case normal, charging, auto
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Wallpaper" }
    static var caseDisplayRepresentations: [WallKind: DisplayRepresentation] {
        [.normal: "Normal", .charging: "Charging", .auto: "Auto (charging when plugged in)"]
    }
}

/// Shared bits for the intents that hand Shortcuts a wallpaper.
@MainActor
enum IntentWall {
    static func spec(_ t: PlugdTheme, charging: Bool = false) -> WallSpec {
        WallSpec(themeID: t.id, style: t.wallStyle, variant: charging ? 1 : 0)
    }
    static func file(_ spec: WallSpec, name: String) throws -> IntentFile {
        guard let img = WallpaperMaker.image(spec), let data = img.pngData() else { throw PlugdIntentError.noImage }
        return IntentFile(data: data, filename: "plugd-\(name).png", type: .png)
    }
    /// Switches Plugd and points Get Wallpaper (normal and charging) at the new theme.
    static func switchTo(_ t: PlugdTheme) {
        AppState.shared.apply(t)
        AutoSetup.target(t)
    }
    /// Your favorites when you have 2 or more, else every theme (yours first).
    static var pool: [PlugdTheme] {
        let app = AppState.shared
        let favs = app.favorites.map { ThemeLibrary.theme(id: $0, custom: app.customThemes) }
        return favs.count >= 2 ? favs : app.allThemes
    }
    /// The i-th theme of the pool, wrapping round; the current theme if the pool is somehow empty.
    static func pick(_ i: Int) -> PlugdTheme {
        let list = pool
        guard !list.isEmpty else { return AppState.shared.theme }
        return list[abs(i) % list.count]
    }
}

/// Returns the normal or charging wallpaper as a picture, for Shortcuts' Set Wallpaper.
struct GetWallpaperIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Wallpaper"
    static var description = IntentDescription("Gives back your Plugd normal or charging wallpaper as a picture. Auto picks charging when the phone is plugged in, so one action works in both charger automations.")

    @Parameter(title: "Which", default: .normal) var which: WallKind

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$which) Plugd wallpaper")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let plugged = AutoTrack.charging
        let charging: Bool
        switch which {
        case .normal: charging = false; AutoTrack.wallpaperShortcut.mark()
        case .charging: charging = true; AutoTrack.chargerOn.mark()
        case .auto: charging = plugged; (plugged ? AutoTrack.chargerOn : AutoTrack.chargerOff).mark()
        }
        let key = charging ? WallpaperMaker.chargingKey : WallpaperMaker.normalKey
        let spec = WallpaperMaker.stored(key) ?? IntentWall.spec(AppState.shared.theme, charging: charging)
        return .result(value: try IntentWall.file(spec, name: charging ? "charging" : "normal"))
    }
}

/// Switches the app theme and hands back its wallpaper. Good for Focus and time-of-day automations.
struct SetThemeIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Plugd Theme"
    static var description = IntentDescription("Changes Plugd's theme (charging screen, widgets, colors) and gives back its wallpaper for Set Wallpaper.")

    @Parameter(title: "Theme") var theme: ThemeEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Set Plugd theme to \(\.$theme)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> & ProvidesDialog {
        IntentWall.switchTo(theme.theme)
        AutoTrack.setTheme.mark()
        let file = try IntentWall.file(IntentWall.spec(theme.theme), name: theme.id)
        return .result(value: file, dialog: "Plugd is now \(theme.theme.name).")
    }
}

/// Next theme in your favorites (or all themes), plus its wallpaper.
struct NextThemeIntent: AppIntent {
    static var title: LocalizedStringResource = "Next Plugd Theme"
    static var description = IntentDescription("Moves Plugd to the next theme in your favorites (all themes if you have fewer than 2) and gives back its wallpaper.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let i = IntentWall.pool.firstIndex { $0.id == AppState.shared.themeID }.map { $0 + 1 } ?? 0
        let t = IntentWall.pick(i)
        IntentWall.switchTo(t)
        AutoTrack.setTheme.mark()
        return .result(value: try IntentWall.file(IntentWall.spec(t), name: t.id))
    }
}

/// A random theme (never the one you have now), plus its wallpaper.
struct RandomThemeIntent: AppIntent {
    static var title: LocalizedStringResource = "Random Plugd Theme"
    static var description = IntentDescription("Switches Plugd to a random theme from your favorites (all themes if you have fewer than 2) and gives back its wallpaper.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let list = IntentWall.pool
        let t = list.filter { $0.id != AppState.shared.themeID }.randomElement() ?? AppState.shared.theme
        IntentWall.switchTo(t)
        AutoTrack.setTheme.mark()
        return .result(value: try IntentWall.file(IntentWall.spec(t), name: t.id))
    }
}

/// Same theme all day, a new one tomorrow. Run it from a daily Time of Day automation.
struct ThemeOfTheDayIntent: AppIntent {
    static var title: LocalizedStringResource = "Plugd Theme of the Day"
    static var description = IntentDescription("Picks today's theme from your favorites (all themes if you have fewer than 2), switches Plugd to it and gives back its wallpaper. Running it twice on one day gives the same theme.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        let t = IntentWall.pick(day)
        IntentWall.switchTo(t)
        AutoTrack.daily.mark()
        return .result(value: try IntentWall.file(IntentWall.spec(t), name: t.id))
    }
}

/// One action for all your Time of Day automations: picks the theme for this part of the day.
struct TimeOfDayThemeIntent: AppIntent {
    static var title: LocalizedStringResource = "Plugd Theme for Time of Day"
    static var description = IntentDescription("Switches Plugd to the theme you picked for this part of the day and gives back its wallpaper. Leave a part empty to keep the theme you have then.")

    @Parameter(title: "Morning (5 to 12)") var morning: ThemeEntity?
    @Parameter(title: "Afternoon (12 to 5)") var afternoon: ThemeEntity?
    @Parameter(title: "Evening (5 to 9)") var evening: ThemeEntity?
    @Parameter(title: "Night (9 to 5)") var night: ThemeEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Plugd theme for the time of day") {
            \.$morning
            \.$afternoon
            \.$evening
            \.$night
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let pick: ThemeEntity?
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: pick = morning
        case 12..<17: pick = afternoon
        case 17..<21: pick = evening
        default: pick = night
        }
        if let pick { IntentWall.switchTo(pick.theme) }
        AutoTrack.daily.mark()
        let t = AppState.shared.theme
        return .result(value: try IntentWall.file(IntentWall.spec(t), name: t.id))
    }
}

enum ShuffleLook: String, AppEnum {
    case any, photo, scrapbook, object
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Look" }
    static var caseDisplayRepresentations: [ShuffleLook: DisplayRepresentation] {
        [.any: "Any", .photo: "Photo", .scrapbook: "Scrapbook", .object: "Floating object"]
    }
}

enum ShufflePool: String, AppEnum {
    case current, favorites, all
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Themes" }
    static var caseDisplayRepresentations: [ShufflePool: DisplayRepresentation] {
        [.current: "Current theme", .favorites: "My favorites", .all: "All themes"]
    }
}

/// A fresh real-photo wallpaper each time, for a daily Shortcuts automation with Set Wallpaper.
struct ShuffleWallpaperIntent: AppIntent {
    static var title: LocalizedStringResource = "Shuffle Wallpaper"
    static var description = IntentDescription("Gives back a different Plugd wallpaper each time: a theme photo, its scrapbook or its floating object.")

    @Parameter(title: "Themes", default: .favorites) var pool: ShufflePool
    @Parameter(title: "Look", default: .any) var look: ShuffleLook
    @Parameter(title: "Also switch Plugd to that theme", default: false) var switchTheme: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Shuffle wallpaper from \(\.$pool)") {
            \.$look
            \.$switchTheme
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let app = AppState.shared
        var themes: [PlugdTheme]
        switch pool {
        case .current: themes = [app.theme]
        case .favorites: themes = app.favorites.map { ThemeLibrary.theme(id: $0, custom: app.customThemes) }
        case .all: themes = ThemeLibrary.all
        }
        if themes.isEmpty { themes = ThemeLibrary.all }
        // every wallpaper each theme can make in the chosen look
        var specs: [WallSpec] = []
        for t in themes {
            let walls = t.wallPhotos.count
            let hasObject = Cutouts.image(t, 1) != nil
            if look == .any || look == .photo { specs.append(WallSpec(themeID: t.id, style: t.wallStyle, variant: 0)) }
            if (look == .any || look == .scrapbook) && walls > 1 { specs.append(WallSpec(themeID: t.id, style: t.wallStyle, variant: 1)) }
            if (look == .any || look == .object) && hasObject { specs.append(WallSpec(themeID: t.id, style: t.wallStyle, variant: ThemeArt.objectDepth)) }
        }
        if specs.isEmpty { specs = [WallSpec(themeID: app.theme.id, style: app.theme.wallStyle, variant: 0)] }
        // don't repeat the last pick
        let lastKey = "plugd.shuffle.last"
        let last = UserDefaults.standard.string(forKey: lastKey)
        let choices = specs.count > 1 ? specs.filter { $0.id != last } : specs
        // Duplicate specs (e.g. deleted favorites all mapping to the fallback) can empty the filter.
        guard let pick = choices.randomElement() ?? specs.first else { throw PlugdIntentError.noImage }
        UserDefaults.standard.set(pick.id, forKey: lastKey)
        if switchTheme { IntentWall.switchTo(ThemeLibrary.theme(id: pick.themeID, custom: app.customThemes)) }
        guard let img = WallpaperMaker.image(pick), let data = img.pngData() else { throw PlugdIntentError.noImage }
        return .result(value: IntentFile(data: data, filename: "plugd-shuffle.png", type: .png))
    }
}

enum PlugdIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noImage
    var localizedStringResource: LocalizedStringResource { "Plugd couldn't draw the wallpaper." }
}

struct PlugdShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenChargeIntent(), phrases: ["Show charging in \(.applicationName)", "\(.applicationName) charging screen"],
                    shortTitle: "Charging Screen", systemImageName: "bolt.fill")
        AppShortcut(intent: GetWallpaperIntent(), phrases: ["Get \(.applicationName) wallpaper"],
                    shortTitle: "Get Wallpaper", systemImageName: "photo")
        AppShortcut(intent: ShuffleWallpaperIntent(), phrases: ["Shuffle \(.applicationName) wallpaper", "New \(.applicationName) wallpaper"],
                    shortTitle: "Shuffle Wallpaper", systemImageName: "shuffle")
        AppShortcut(intent: SetThemeIntent(), phrases: ["Change \(.applicationName) theme", "Set \(.applicationName) theme"],
                    shortTitle: "Set Theme", systemImageName: "paintpalette")
        AppShortcut(intent: NextThemeIntent(), phrases: ["Next \(.applicationName) theme"],
                    shortTitle: "Next Theme", systemImageName: "forward.fill")
        AppShortcut(intent: RandomThemeIntent(), phrases: ["Random \(.applicationName) theme", "Surprise me with \(.applicationName)"],
                    shortTitle: "Random Theme", systemImageName: "dice.fill")
        AppShortcut(intent: ThemeOfTheDayIntent(), phrases: ["\(.applicationName) theme of the day"],
                    shortTitle: "Theme of the Day", systemImageName: "calendar")
        AppShortcut(intent: TimeOfDayThemeIntent(), phrases: ["\(.applicationName) time of day theme"],
                    shortTitle: "Time of Day Theme", systemImageName: "clock.fill")
        AppShortcut(intent: PluggedInIntent(), phrases: ["\(.applicationName) plugged in", "\(.applicationName) charging mode"],
                    shortTitle: "Plugged In", systemImageName: "bolt.fill")
        AppShortcut(intent: UnpluggedIntent(), phrases: ["\(.applicationName) unplugged", "End \(.applicationName) charge timer"],
                    shortTitle: "Unplugged", systemImageName: "bolt.slash.fill")
    }
}
