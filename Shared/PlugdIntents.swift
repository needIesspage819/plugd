import AppIntents
import SwiftUI

/// Any built-in theme as a Shortcuts / widget choice. Grows with the library, no code change needed.
struct ThemeEntity: AppEntity {
    let id: String
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Theme" }
    static var defaultQuery = ThemeEntityQuery()
    var displayRepresentation: DisplayRepresentation {
        let t = theme
        return DisplayRepresentation(title: "\(t.name)", subtitle: "\(t.vibe)")
    }
    var theme: PlugdTheme { SharedStore.theme(id: id) }

    /// The theme for widgets when none is picked: the last theme the app saved.
    static var current: PlugdTheme { SharedStore.theme(id: SharedStore.themeID) }
}

struct ThemeEntityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [ThemeEntity] {
        let all = Self.themes
        return identifiers.filter { id in all.contains { $0.id == id } }.map(ThemeEntity.init(id:))
    }
    /// Your own themes first (only visible to widgets when the App Group works), then the built-ins.
    static var themes: [PlugdTheme] { SharedStore.customThemes + ThemeLibrary.all }
    func entities(matching string: String) async throws -> [ThemeEntity] {
        let q = string.lowercased()
        return Self.themes.filter { $0.name.lowercased().contains(q) || $0.tags.contains { $0.lowercased().contains(q) } }
            .map { ThemeEntity(id: $0.id) }
    }
    func suggestedEntities() async throws -> [ThemeEntity] { Self.themes.map { ThemeEntity(id: $0.id) } }
}

/// Opens Plugd's full-screen charging show. Used by the Control Center button and Shortcuts.
struct OpenChargeIntent: AppIntent {
    static var title: LocalizedStringResource = "Show Charging Screen"
    static var description = IntentDescription("Opens Plugd's full-screen charging animation.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        // run while plugged in = most likely the "charger connected" automation (Control Center taps can be unplugged)
        if AutoTrack.charging { AutoTrack.chargingScreen.mark() }
        UserDefaults.standard.set(true, forKey: "plugd.pendingCharge")
        NotificationCenter.default.post(name: .plugdShowCharging, object: nil)
        return .result()
    }
}

/// Which Shortcuts automations have really run, so the app's Automations list can tick them off by itself.
/// shortcut: iOS has no API to list a user's automations, so "seen running" is the only honest signal.
/// Kept in the App Group (with a local copy) so widgets can read it too; old local-only records still count.
enum AutoTrack: String, CaseIterable {
    // Older generic Get Wallpaper runs are not evidence that a named shortcut finished.
    case wallpaperShortcut = "namedWallpaperShortcut"
    case chargerOn, chargerOff, chargingScreen, chargeTimer, daily, setTheme
    var key: String { "plugd.auto.seen.\(rawValue)" }
    var lastSeen: Date? { SharedStore.object(key) as? Date }
    func mark(_ at: Date = Date()) {
        UserDefaults.standard.set(at, forKey: key)
        SharedStore.mirror(at, key)
    }
    func reset() {
        UserDefaults.standard.removeObject(forKey: key)
        SharedStore.group?.removeObject(forKey: key)
    }

    /// Plugged in right now (full on the charger counts).
    @MainActor static var charging: Bool {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let s = UIDevice.current.batteryState
        return s == .charging || s == .full
    }
}

extension Notification.Name {
    static let plugdShowCharging = Notification.Name("plugd.showCharging")
}
