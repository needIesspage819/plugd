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

    @Parameter(title: "Theme") var theme: ThemeChoice

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard theme != .current else { return .result(dialog: "Theme unchanged.") }
        AppState.shared.themeID = theme.rawValue
        return .result(dialog: "Plugd is now \(theme.theme.name).")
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
        AppShortcut(intent: SetThemeIntent(), phrases: ["Change \(.applicationName) theme"],
                    shortTitle: "Set Theme", systemImageName: "paintpalette")
    }
}
