import AppIntents
import UIKit
import UniformTypeIdentifiers

enum WallKind: String, AppEnum {
    case normal, charging
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Wallpaper" }
    static var caseDisplayRepresentations: [WallKind: DisplayRepresentation] { [.normal: "Normal", .charging: "Charging"] }
}

/// Returns the normal or charging wallpaper as a picture, for Shortcuts' Set Wallpaper.
struct GetWallpaperIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Wallpaper"
    static var description = IntentDescription("Gives back your Plugd normal or charging wallpaper as a picture.")

    @Parameter(title: "Which", default: .charging) var which: WallKind

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let key = which == .charging ? WallpaperMaker.chargingKey : WallpaperMaker.normalKey
        let theme = AppState.shared.theme
        let spec = WallpaperMaker.stored(key) ?? WallSpec(themeID: theme.id, style: theme.wallStyle, variant: which == .charging ? 1 : 0)
        guard let img = WallpaperMaker.image(spec), let data = img.pngData() else {
            throw PlugdIntentError.noImage
        }
        return .result(value: IntentFile(data: data, filename: "plugd-\(which.rawValue).png", type: .png))
    }
}

/// Switches the app theme. Good for time-of-day automations.
struct SetThemeIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Plugd Theme"
    static var description = IntentDescription("Changes Plugd's theme.")

    @Parameter(title: "Theme") var theme: ThemeEntity

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        AppState.shared.themeID = theme.id
        return .result(dialog: "Plugd is now \(theme.theme.name).")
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
        let pick = choices.randomElement()!
        UserDefaults.standard.set(pick.id, forKey: lastKey)
        if switchTheme { app.themeID = pick.themeID }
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
        AppShortcut(intent: SetThemeIntent(), phrases: ["Change \(.applicationName) theme"],
                    shortTitle: "Set Theme", systemImageName: "paintpalette")
    }
}
