import SwiftUI
import Combine
import WidgetKit

enum AppTab: Hashable { case home, themes, create, icons, walls, charge }

/// App-wide settings and the current theme. Saved in UserDefaults.
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    private let d = UserDefaults.standard

    @Published var tab: AppTab = .home
    @Published var showCharging = false
    @Published var toast: String?

    @Published var themeID: String {
        didSet { d.set(themeID, forKey: "plugd.theme"); SharedStore.mirror(themeID, "plugd.theme"); WidgetCenter.shared.reloadAllTimelines() }
    }
    @Published var customThemes: [PlugdTheme] { didSet { saveCustom() } }
    @Published var favorites: [String] { didSet { d.set(favorites, forKey: "plugd.favorites") } }
    /// Themes used lately, newest first.
    @Published var recent: [String] { didSet { d.set(recent, forKey: "plugd.recent") } }
    @Published var chargeStyle: ChargeStyle { didSet { d.set(chargeStyle.rawValue, forKey: "plugd.chargeStyle") } }
    @Published var onboarded: Bool { didSet { d.set(onboarded, forKey: "plugd.onboarded") } }

    @Published var autoChargeScreen: Bool { didSet { d.set(autoChargeScreen, forKey: "plugd.autoCharge") } }
    @Published var chargeActivityIcon: ChargeActivityIcon {
        didSet { d.set(chargeActivityIcon.rawValue, forKey: "plugd.chargeActivityIcon") }
    }
    @Published var liveActivity: Bool { didSet { d.set(liveActivity, forKey: "plugd.liveActivity") } }
    @Published var notifyFull: Bool { didSet { d.set(notifyFull, forKey: "plugd.notifyFull") } }
    @Published var notify80: Bool { didSet { d.set(notify80, forKey: "plugd.notify80") } }
    @Published var keepAwake: Bool { didSet { d.set(keepAwake, forKey: "plugd.keepAwake") } }
    @Published var haptics: Bool { didSet { d.set(haptics, forKey: "plugd.haptics") } }
    @Published var showSeconds: Bool { didSet { d.set(showSeconds, forKey: "plugd.showSeconds") } }
    /// Live screen behind the charging show. nil uses the theme's own live screen.
    @Published var liveCharging: Bool { didSet { d.set(liveCharging, forKey: "plugd.liveCharging") } }

    init() {
        let d = UserDefaults.standard
        func bool(_ k: String, _ def: Bool) -> Bool { d.object(forKey: k) == nil ? def : d.bool(forKey: k) }
        themeID = d.string(forKey: "plugd.theme") ?? ThemeLibrary.fallback.id
        favorites = d.stringArray(forKey: "plugd.favorites") ?? []
        recent = d.stringArray(forKey: "plugd.recent") ?? []
        chargeStyle = ChargeStyle(rawValue: d.string(forKey: "plugd.chargeStyle") ?? "") ?? .liquid
        onboarded = d.bool(forKey: "plugd.onboarded")
        autoChargeScreen = bool("plugd.autoCharge", true)
        chargeActivityIcon = d.string(forKey: "plugd.chargeActivityIcon")
            .flatMap(ChargeActivityIcon.init(rawValue:)) ?? .theme
        liveActivity = bool("plugd.liveActivity", true)
        notifyFull = bool("plugd.notifyFull", true)
        notify80 = bool("plugd.notify80", false)
        keepAwake = bool("plugd.keepAwake", true)
        haptics = bool("plugd.haptics", true)
        showSeconds = bool("plugd.showSeconds", false)
        liveCharging = bool("plugd.liveCharging", true)
        if let data = d.data(forKey: "plugd.customThemes"),
           let list = try? JSONDecoder().decode([PlugdTheme].self, from: data) {
            customThemes = list
        } else {
            customThemes = []
        }
        // Existing installs: copy what widgets need into the App Group once per launch.
        SharedStore.mirror(themeID, "plugd.theme")
        SharedStore.mirror(d.data(forKey: "plugd.customThemes"), "plugd.customThemes")
        if Snapshot.isOn {
            onboarded = Snapshot.screen != "onboarding"
            themeID = Snapshot.themeID ?? ThemeLibrary.fallback.id
            let g = ThemeLibrary.gallery.map(\.id)
            favorites = Array(g.suffix(3))
            recent = Array(g.prefix(4))
        }
        // Decode the current wallpaper off the main thread while the first screen builds (PhotoBank caches it).
        if let first = theme.wallPhotos.first {
            DispatchQueue.global(qos: .userInitiated).async { _ = PhotoBank.image(first) }
        }
    }

    var theme: PlugdTheme { ThemeLibrary.theme(id: themeID, custom: customThemes) }
    var allThemes: [PlugdTheme] { customThemes + ThemeLibrary.gallery }

    func apply(_ theme: PlugdTheme, withChargeStyle: Bool = true) {
        StockArt.prefetchFull(theme)
        let previous = themeID
        withAnimation(.spring(duration: 0.45)) {
            if previous != theme.id { recent = Array(([previous] + recent.filter { $0 != previous && $0 != theme.id }).prefix(8)) }
            themeID = theme.id
            if previous != theme.id { IconStore.shared.saved.style = nil }
            if withChargeStyle { chargeStyle = theme.chargeStyle }
        }
        flash("\(theme.name) applied")
    }

    func toggleFavorite(_ id: String) {
        if let i = favorites.firstIndex(of: id) { favorites.remove(at: i) } else { favorites.append(id) }
    }

    func saveCustomTheme(_ theme: PlugdTheme) {
        if let i = customThemes.firstIndex(where: { $0.id == theme.id }) { customThemes[i] = theme }
        else { customThemes.insert(theme, at: 0) }
    }

    func deleteCustomTheme(_ id: String) {
        if let t = customThemes.first(where: { $0.id == id }), let p = t.photos { PhotoBank.delete(p) }
        PhotoBank.delete((1...3).map { Cutouts.ownName(id, $0) }); Cutouts.forget(id)
        customThemes.removeAll { $0.id == id }
        recent.removeAll { $0 == id }
        favorites.removeAll { $0 == id }
        if themeID == id { themeID = ThemeLibrary.fallback.id }
    }

    func flash(_ text: String) {
        withAnimation(.spring(duration: 0.35)) { toast = text }
        let current = text
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            if toast == current { withAnimation(.easeOut(duration: 0.3)) { toast = nil } }
        }
    }

    private func saveCustom() {
        guard let data = try? JSONEncoder().encode(customThemes) else { return }
        d.set(data, forKey: "plugd.customThemes")
        SharedStore.mirror(data, "plugd.customThemes")
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// Launch arguments used by the GitHub build to take screenshots of every screen.
enum Snapshot {
    static let args = ProcessInfo.processInfo.arguments
    static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: key), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static let screen: String? = value("-snapshot")
    static let themeID: String? = value("-snapTheme")
    static var isOn: Bool { screen != nil }
}
