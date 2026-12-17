import UIKit

/// Tells which catalog apps are on this phone, so Plugd only makes icons for apps you have.
/// iOS lets an app ask about at most 50 URL schemes (listed in Info.plist), so some apps are "unknown".
enum InstalledApps {
    private static let allowed: Set<String> = Set(Bundle.main.object(forInfoDictionaryKey: "LSApplicationQueriesSchemes") as? [String] ?? [])
    private static var cache: [String: Bool] = [:]

    /// true = on this phone, false = not installed, nil = iOS won't say (we keep it unless you untick it).
    @MainActor
    static func check(_ app: CatalogApp) -> Bool? {
        if app.category == .apple || app.category == .custom || app.id == "plugd" { return true }
        guard let r = app.url.range(of: "://") else { return nil }
        let scheme = String(app.url[..<r.lowerBound]).lowercased()
        if scheme == "http" || scheme == "https" { return nil }
        guard allowed.contains(scheme), let url = URL(string: scheme + "://") else { return nil }
        if let hit = cache[scheme] { return hit }
        let yes = UIApplication.shared.canOpenURL(url)
        cache[scheme] = yes
        return yes
    }

    @MainActor static func isMissing(_ app: CatalogApp) -> Bool { check(app) == false }

    /// Call when the app comes back to the front: you may have installed or deleted apps.
    @MainActor static func refresh() { cache.removeAll() }
}
