import Foundation

/// Storage the app and the widget extension both see (App Group "group.com.plugd.app").
/// Falls back to the process's own UserDefaults / Documents when the group is missing
/// (unsigned build, or a signer that drops app groups): widgets then show the fallback theme, nothing crashes.
enum SharedStore {
    static let groupID = "group.com.plugd.app"
    /// Group folder, or nil when this build has no App Group entitlement.
    static let container: URL? = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
    /// Group defaults, or nil when the group is missing (then reads use .standard only).
    static let group: UserDefaults? = container == nil ? nil : UserDefaults(suiteName: groupID)

    /// Group value first, then this process's own defaults (same key names as AppState).
    static func object(_ key: String) -> Any? { group?.object(forKey: key) ?? UserDefaults.standard.object(forKey: key) }
    /// Copies an app setting into the group so widgets can read it. No-op without the group.
    static func mirror(_ value: Any?, _ key: String) { group?.set(value, forKey: key) }

    static var themeID: String { object("plugd.theme") as? String ?? "" }
    static var customThemes: [PlugdTheme] {
        guard let data = object("plugd.customThemes") as? Data else { return [] }
        return (try? JSONDecoder().decode([PlugdTheme].self, from: data)) ?? []
    }
    /// Built-in or custom theme by id (custom themes only resolve in widgets when the group works).
    static func theme(id: String) -> PlugdTheme { ThemeLibrary.theme(id: id, custom: customThemes) }
}
