import SwiftUI
import UIKit
import Photos

/// The least-tap paths iOS allows: Shortcuts sets the wallpaper (and swaps it on the charger),
/// Shortcuts icons open apps with no Safari and no "Open?" prompt, and a widget guide.
extension Notification.Name {
    static let plugdWallpaperSet = Notification.Name("plugd.wallpaper.set")
}

enum AutoSetup {
    static let shortcutName = "Plugd Wallpaper"
    static let readyKey = "plugd.shortcut.ready"

    /// You said you made it, or iOS has run it.
    static var shortcutReady: Bool {
        get { UserDefaults.standard.bool(forKey: readyKey) || AutoTrack.wallpaperShortcut.lastSeen != nil }
        set {
            UserDefaults.standard.set(newValue, forKey: readyKey)
            if !newValue { AutoTrack.wallpaperShortcut.reset() }
        }
    }

    /// Runs the shortcut, then Shortcuts brings you straight back to Plugd.
    /// x-error and x-cancel come back as plugd://wallset?r=error|cancel so the app can fall back.
    static var runURL: URL {
        let n = shortcutName.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? shortcutName
        return URL(string: "shortcuts://x-callback-url/run-shortcut?name=\(n)&x-success=plugd%3A%2F%2Fwallset%3Fr%3Dok&x-error=plugd%3A%2F%2Fwallset%3Fr%3Derror&x-cancel=plugd%3A%2F%2Fwallset%3Fr%3Dcancel")!
    }

    enum Callback { case ok, error, cancel }
    /// Reads plugd://wallset?r=... (old links with no r count as ok).
    static func callback(_ url: URL?) -> Callback {
        let r = url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems?.first { $0.name == "r" }?.value
        switch r {
        case "error": return .error
        case "cancel": return .cancel
        default: return .ok
        }
    }
    static let shortcutsApp = URL(string: "shortcuts://")!
    static let newShortcut = URL(string: "shortcuts://create-shortcut")!
    static let automations = URL(string: "shortcuts://")!

    /// Points Shortcuts' Get Wallpaper at this theme (normal and charging).
    @MainActor
    static func target(_ theme: PlugdTheme) {
        WallpaperMaker.store(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: 0), key: WallpaperMaker.normalKey)
        WallpaperMaker.store(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: 1), key: WallpaperMaker.chargingKey)
    }
}

private struct Step: View {
    let n: Int; let title: String; let detail: String; let accent: Color; let onAccent: Color
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)").font(.system(size: 13, weight: .bold)).frame(width: 24, height: 24)
                .background(Circle().fill(accent)).foregroundStyle(onAccent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                if !detail.isEmpty {
                    Text(detail).font(.footnote).foregroundStyle(Color.primary.opacity(0.65)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

private struct GuideCard<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.primary.opacity(0.07)))
    }
}

/// Set once, then every theme change sets the wallpaper by itself.
struct WallpaperShortcutSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let theme: PlugdTheme
    @State private var ready = AutoSetup.shortcutReady
    @State private var testNote: String?

    var body: some View {
        let t = theme
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Wallpaper by itself").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("Make one shortcut, once. After that Plugd sets your Home and Lock Screen wallpaper itself every time you apply a theme, and swaps it when you plug in.")
                            .font(.subheadline).foregroundStyle(t.ink.opacity(0.7))

                        GuideCard(title: "1. Make the shortcut (one time, about a minute)") {
                            Step(n: 1, title: "Tap Open Shortcuts below, then + (new shortcut).", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "Search Plugd, add Get Wallpaper. Tap Charging and pick Normal.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Search Set Wallpaper and add it. Pick Lock Screen and Home Screen.", detail: "Tap the arrow on it and turn off Show Preview, so it never asks.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 4, title: "Name it exactly: \(AutoSetup.shortcutName)", detail: "Tap the name at the top. Then tap Done.", accent: t.accent, onAccent: t.onAccent)
                            Button { openURL(AutoSetup.newShortcut) } label: { Label("Open Shortcuts", systemImage: "square.stack.3d.up.fill") }
                                .buttonStyle(SecondaryButtonStyle(theme: t))
                        }

                        GuideCard(title: "2. Swap on the charger (optional)") {
                            Step(n: 1, title: "Shortcuts > Automation > + > Charger.", detail: "Pick Is Connected, then Run Immediately.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "New blank automation: Get Wallpaper set to Auto, then Set Wallpaper.", detail: "Turn off Show Preview here too. Auto gives the charging one while plugged in.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Make a second one for Is Disconnected with the same two actions.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Button { openURL(AutoSetup.automations) } label: { Label("Open Automations", systemImage: "bolt.badge.automatic.fill") }
                                .buttonStyle(SecondaryButtonStyle(theme: t))
                        }

                        Toggle(isOn: $ready) { Label("I made the shortcut", systemImage: "checkmark.seal.fill") }
                            .tint(t.accent)
                            .onChange(of: ready) { _, v in AutoSetup.shortcutReady = v }

                        Button {
                            AutoSetup.target(theme)
                            AutoSetup.shortcutReady = true; ready = true; testNote = nil
                            openURL(AutoSetup.runURL)
                        } label: { Label("Test it now", systemImage: "play.fill") }
                        .buttonStyle(PrimaryButtonStyle(theme: t))
                        if let testNote { Text(testNote).font(.footnote).foregroundStyle(t.ink.opacity(0.8)) }

                        Text("Apple doesn't let any app set the wallpaper on its own. A shortcut you made is the one allowed way, and it runs with no prompts once Show Preview is off.")
                            .font(.caption).foregroundStyle(t.ink.opacity(0.55))
                    }
                    .foregroundStyle(t.ink)
                    .padding(20)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(t.scheme)
        .onReceive(NotificationCenter.default.publisher(for: .plugdWallpaperSet)) { n in
            switch AutoSetup.callback(n.object as? URL) {
            case .ok: testNote = "It worked. Your wallpaper is set."
            case .cancel: testNote = "The shortcut was stopped before it finished."
            case .error:
                AutoSetup.shortcutReady = false; ready = false
                testNote = "Shortcuts couldn't find \"\(AutoSetup.shortcutName)\". Check the name matches exactly."
            }
        }
    }
}

/// Icons that open the real app straight away: Shortcuts "Open App" icons.
struct ShortcutIconsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @ObservedObject var store = IconStore.shared
    let theme: PlugdTheme
    @State private var saved = 0
    @State private var saving = false
    @State private var saveError: String?
    @State private var needsPhotos = false

    var body: some View {
        let t = theme
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Icons with no prompt").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("These open the real app right away. No Safari, no \"Open this app?\" box. iOS only shows a small banner for a second.")
                            .font(.subheadline).foregroundStyle(t.ink.opacity(0.7))

                        if store.selectedApps.isEmpty {
                            Text("No apps picked yet. Pick your apps in the Icons tab, then come back here.")
                                .font(.footnote).foregroundStyle(t.ink.opacity(0.75))
                        } else {
                            Button { Task { await saveIcons() } } label: {
                                if saving {
                                    ProgressView().tint(t.onAccent)
                                } else {
                                    Label(saved > 0 ? "Saved \(saved) icons to Photos" : "Save \(store.selectedApps.count) icons to Photos", systemImage: "square.and.arrow.down.fill")
                                }
                            }
                            .buttonStyle(PrimaryButtonStyle(theme: t))
                            .disabled(saving)
                        }
                        if let saveError {
                            Text(saveError).font(.footnote).foregroundStyle(.red)
                        }
                        if needsPhotos {
                            Button { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } } label: {
                                Label("Open Settings", systemImage: "gear")
                            }
                            .buttonStyle(SecondaryButtonStyle(theme: t))
                        }

                        GuideCard(title: "For each app (about 15 seconds each)") {
                            Step(n: 1, title: "Shortcuts > + > Add Action > Open App.", detail: "Tap App and pick the app.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "Tap the share button > Add to Home Screen.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Tap the small icon > Choose Photo > pick its Plugd icon.", detail: "Type the app's name, tap Add.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 4, title: "Move the old app icon to the App Library.", detail: "Hold it > Remove App > Remove from Home Screen. The app stays installed.", accent: t.accent, onAccent: t.onAccent)
                            Button { openURL(AutoSetup.newShortcut) } label: { Label("Open Shortcuts", systemImage: "square.stack.3d.up.fill") }
                                .buttonStyle(SecondaryButtonStyle(theme: t))
                        }

                        Text("Why not all at once? Only a profile can add many icons in one go, and iOS makes profile icons go through Safari with a prompt. Apple has no way for any app, WallPics included, to add Shortcuts icons for you.")
                            .font(.caption).foregroundStyle(t.ink.opacity(0.55))
                    }
                    .foregroundStyle(t.ink)
                    .padding(20)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(t.scheme)
    }

    private func saveIcons() async {
        saveError = nil
        needsPhotos = false
        var status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined { status = await PHPhotoLibrary.requestAuthorization(for: .addOnly) }
        guard status == .authorized || status == .limited else {
            needsPhotos = true
            saveError = "Plugd can't add to Photos. Turn on Photos for Plugd in Settings (Add Photos Only is enough), then try again."
            return
        }
        saving = true
        defer { saving = false }
        let style = store.saved.style ?? theme.iconStyle
        var n = 0
        for app in store.selectedApps {
            guard let data = IconPackBuilder.png(app: app, theme: theme, style: style, custom: store.photos[app.id], monogram: store.saved.monogram),
                  let img = UIImage(data: data) else { continue }
            UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
            n += 1
        }
        saved = n
        if n == 0 { saveError = "Couldn't make the icons. Try again." } else { Haptics.success() }
    }
}

/// Apple only lets you add widgets by hand. This shows the fastest way.
struct WidgetGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    let theme: PlugdTheme

    var body: some View {
        let t = theme
        let names = HomeLayout.pick(for: t).widgetNames
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Add your widgets").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("iOS never lets an app place widgets itself, so this part is yours. It takes about 30 seconds.")
                            .font(.subheadline).foregroundStyle(t.ink.opacity(0.7))

                        GuideCard(title: "Home Screen") {
                            Step(n: 1, title: "Hold an empty spot on the Home Screen until icons wiggle.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "Tap Edit (top left) > Add Widget.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Search Plugd. Swipe to the size you want and tap Add Widget.", detail: names.isEmpty ? "" : "For this theme's look add: \(names.joined(separator: ", ")).", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 4, title: "Hold the widget > Edit Widget > pick \(theme.name).", detail: "Stack the same widget on top of itself to make a Smart Stack you can swipe.", accent: t.accent, onAccent: t.onAccent)
                        }
                        GuideCard(title: "Lock Screen") {
                            Step(n: 1, title: "Hold the Lock Screen > Customize > Lock Screen.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "Tap the box under the clock > search Plugd.", detail: "Add the battery and charge time widgets.", accent: t.accent, onAccent: t.onAccent)
                        }
                        GuideCard(title: "Control Center") {
                            Step(n: 1, title: "Swipe down from the top right, hold the empty area > Add a Control.", detail: "Search Plugd to add the charging screen button.", accent: t.accent, onAccent: t.onAccent)
                        }
                    }
                    .foregroundStyle(t.ink)
                    .padding(20)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(t.scheme)
    }
}

/// Every automation worth having. Each row ticks itself the first time iOS runs it,
/// because iOS gives apps no way to read or make your automations.
struct AutomationsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    let theme: PlugdTheme
    @State private var open: AutoTrack? = .wallpaperShortcut
    @State private var refresh = 0
    @State private var testNote: String?

    struct Item {
        let track: AutoTrack, title: String, what: String, symbol: String, steps: [String]
    }

    static let items: [Item] = [
        Item(track: .wallpaperShortcut, title: "Wallpaper shortcut", what: "Lets Do it all set your Home and Lock Screen with no taps.", symbol: "wand.and.rays",
             steps: ["Shortcuts > + (new shortcut).",
                     "Search Plugd, add Get Wallpaper and set it to Normal.",
                     "Add Set Wallpaper, pick Lock Screen and Home Screen, open its arrow and turn off Show Preview.",
                     "Name it exactly \(AutoSetup.shortcutName), tap Done."]),
        Item(track: .chargerOn, title: "Charging wallpaper on plug-in", what: "Swaps to the charging wallpaper when you plug in.", symbol: "bolt.fill",
             steps: ["Shortcuts > Automation > + > Charger > Is Connected > Run Immediately.",
                     "Add Plugd Get Wallpaper and set it to Auto.",
                     "Add Set Wallpaper (Lock and Home) and turn off Show Preview."]),
        Item(track: .chargerOff, title: "Normal wallpaper on unplug", what: "Puts the normal wallpaper back when you unplug.", symbol: "bolt.slash.fill",
             steps: ["Shortcuts > Automation > + > Charger > Is Disconnected > Run Immediately.",
                     "Same two actions: Get Wallpaper (Auto), then Set Wallpaper."]),
        Item(track: .chargingScreen, title: "Charging screen on plug-in", what: "Opens Plugd's charging show when you plug in.", symbol: "battery.100percent.bolt",
             steps: ["Open your Is Connected automation (or make one).",
                     "Add Plugd Show Charging Screen at the end.",
                     "iOS only opens apps while the phone is unlocked, so it shows when you unlock."]),
        Item(track: .daily, title: "New theme every day", what: "A different favorite each morning, wallpaper included.", symbol: "calendar",
             steps: ["Shortcuts > Automation > + > Time of Day > 7:00 AM, Daily > Run Immediately.",
                     "Add Plugd Theme of the Day, then Set Wallpaper (Show Preview off).",
                     "Want one per part of the day? Use Plugd Theme for Time of Day instead, pick 4 themes, and make one automation for each time."]),
        Item(track: .setTheme, title: "Theme per Focus", what: "Work, Sleep or Gym each get their own look.", symbol: "moon.fill",
             steps: ["Shortcuts > Automation > + > Focus > pick one > When Turning On > Run Immediately.",
                     "Add Set Plugd Theme and pick a theme, then Set Wallpaper (Show Preview off)."]),
    ]

    var body: some View {
        let t = theme
        let done = Self.items.filter { $0.track.lastSeen != nil }.count
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Automations").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("\(done) of \(Self.items.count) running")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(done > 0 ? t.accent : t.ink.opacity(0.7))
                        ProgressView(value: Double(done), total: Double(Self.items.count)).tint(t.accent)

                        ForEach(Self.items, id: \.track) { item in row(item, t) }

                        Button { openURL(AutoSetup.shortcutsApp) } label: { Label("Open Shortcuts", systemImage: "square.stack.3d.up.fill") }
                            .buttonStyle(PrimaryButtonStyle(theme: t))

                        Text("Apple doesn't let apps make shortcuts or automations, or see yours, so you build each one once. Every row ticks itself after its first run. In each automation, turn off Notify When Run to hide the banner.")
                            .font(.caption).foregroundStyle(t.ink.opacity(0.55))
                    }
                    .id(refresh)
                    .foregroundStyle(t.ink)
                    .padding(20)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(t.scheme)
        .onChange(of: phase) { _, p in if p == .active { refresh += 1 } }
        .onReceive(NotificationCenter.default.publisher(for: .plugdWallpaperSet)) { n in
            switch AutoSetup.callback(n.object as? URL) {
            case .ok: testNote = "It worked. Your wallpaper is set."
            case .cancel: testNote = "The shortcut was stopped before it finished."
            case .error:
                AutoSetup.shortcutReady = false
                testNote = "Shortcuts couldn't run \"\(AutoSetup.shortcutName)\". Check the name matches exactly."
            }
            refresh += 1
        }
    }

    private func row(_ item: Item, _ t: PlugdTheme) -> some View {
        let seen = item.track.lastSeen
        let isOpen = open == item.track
        let caption: String = seen.map { (d: Date) -> String in "Ran " + d.formatted(.relative(presentation: .named)) } ?? item.what
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.spring(duration: 0.3)) { open = isOpen ? nil : item.track }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: seen != nil ? "checkmark.circle.fill" : item.symbol)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(seen != nil ? t.accent : t.ink.opacity(0.75))
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.system(size: 15, weight: .semibold))
                        Text(caption)
                            .font(.footnote).foregroundStyle(t.ink.opacity(0.6))
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down").font(.footnote.weight(.bold))
                        .rotationEffect(.degrees(isOpen ? 180 : 0)).foregroundStyle(t.ink.opacity(0.5))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isOpen {
                ForEach(Array(item.steps.enumerated()), id: \.offset) { i, step in
                    Step(n: i + 1, title: step, detail: "", accent: t.accent, onAccent: t.onAccent)
                }
                if item.track == .wallpaperShortcut {
                    Button {
                        AutoSetup.target(theme)
                        testNote = nil
                        openURL(AutoSetup.runURL)
                    } label: { Label("Test it now", systemImage: "play.fill") }
                    .buttonStyle(SecondaryButtonStyle(theme: t))
                    if let testNote { Text(testNote).font(.footnote).foregroundStyle(t.ink.opacity(0.75)) }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(t.ink.opacity(0.07)))
    }
}
