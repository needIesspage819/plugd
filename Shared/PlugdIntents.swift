import AppIntents
import SwiftUI

/// Any built-in theme as a Shortcuts / widget choice. Grows with the library, no code change needed.
struct ThemeEntity: AppEntity {
    let id: String
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Theme" }
    static var defaultQuery = ThemeEntityQuery()
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(ThemeLibrary.theme(id: id).name)", subtitle: "\(ThemeLibrary.theme(id: id).vibe)")
    }
    var theme: PlugdTheme { ThemeLibrary.theme(id: id) }

    /// The theme for widgets when none is picked: the last theme the app saved.
    static var current: PlugdTheme { ThemeLibrary.theme(id: UserDefaults.standard.string(forKey: "plugd.theme") ?? "") }
}

struct ThemeEntityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [ThemeEntity] {
        identifiers.filter { id in ThemeLibrary.all.contains { $0.id == id } }.map(ThemeEntity.init(id:))
    }
    func entities(matching string: String) async throws -> [ThemeEntity] {
        let q = string.lowercased()
        return ThemeLibrary.all.filter { $0.name.lowercased().contains(q) || $0.tags.contains { $0.lowercased().contains(q) } }
            .map { ThemeEntity(id: $0.id) }
    }
    func suggestedEntities() async throws -> [ThemeEntity] { ThemeLibrary.all.map { ThemeEntity(id: $0.id) } }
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
