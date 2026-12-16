import AppIntents
import SwiftUI

/// Built-in themes as a Shortcuts / widget choice. Raw values match theme ids.
enum ThemeChoice: String, AppEnum {
    case current, neonVolt, midnightGlass, sunsetDrive, matcha, cherryBlossom, oceanDeep, monoNoir, paperWhite, vaporwave, ember, borealis, lavenderHaze, goldRush, forest, candyPop, cyberRed, arctic, espresso

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Theme" }
    static var caseDisplayRepresentations: [ThemeChoice: DisplayRepresentation] { [
        .current: "Current theme",
        .neonVolt: "Neon Volt",
        .midnightGlass: "Midnight Glass",
        .sunsetDrive: "Sunset Drive",
        .matcha: "Matcha",
        .cherryBlossom: "Cherry Blossom",
        .oceanDeep: "Ocean Deep",
        .monoNoir: "Mono Noir",
        .paperWhite: "Paper White",
        .vaporwave: "Vaporwave",
        .ember: "Ember",
        .borealis: "Borealis",
        .lavenderHaze: "Lavender Haze",
        .goldRush: "Gold Rush",
        .forest: "Forest",
        .candyPop: "Candy Pop",
        .cyberRed: "Cyber Red",
        .arctic: "Arctic",
        .espresso: "Espresso",
    ] }

    /// The theme for widgets. "current" uses the last theme the app saved.
    var theme: PlugdTheme {
        if self == .current {
            let id = UserDefaults.standard.string(forKey: "plugd.theme") ?? ""
            return ThemeLibrary.theme(id: id)
        }
        return ThemeLibrary.theme(id: rawValue)
    }
}

/// Opens Plugd's full-screen charging show. Used by the Control Center button and Shortcuts.
struct OpenChargeIntent: AppIntent {
    static var title: LocalizedStringResource = "Show Charging Screen"
    static var description = IntentDescription("Opens Plugd's full-screen charging animation.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(true, forKey: "plugd.pendingCharge")
        NotificationCenter.default.post(name: .plugdShowCharging, object: nil)
        return .result()
    }
}

extension Notification.Name {
    static let plugdShowCharging = Notification.Name("plugd.showCharging")
}
