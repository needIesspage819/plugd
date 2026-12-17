import SwiftUI
import UIKit

/// The least-tap paths iOS allows: Shortcuts sets the wallpaper (and swaps it on the charger),
/// Shortcuts icons open apps with no Safari and no "Open?" prompt, and a widget guide.
extension Notification.Name {
    static let plugdWallpaperSet = Notification.Name("plugd.wallpaper.set")
}

enum AutoSetup {
    static let shortcutName = "Plugd Wallpaper"
    static let readyKey = "plugd.shortcut.ready"

    static var shortcutReady: Bool {
        get { UserDefaults.standard.bool(forKey: readyKey) }
        set { UserDefaults.standard.set(newValue, forKey: readyKey) }
    }

    /// Runs the shortcut, then Shortcuts brings you straight back to Plugd.
    static var runURL: URL {
        let n = shortcutName.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? shortcutName
        return URL(string: "shortcuts://x-callback-url/run-shortcut?name=\(n)&x-success=plugd%3A%2F%2Fwallset&x-error=plugd%3A%2F%2Fwallset")!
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
                    Text(detail).font(.footnote).foregroundStyle(.white.opacity(0.65)).fixedSize(horizontal: false, vertical: true)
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
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white.opacity(0.07)))
    }
}

/// Set once, then every theme change sets the wallpaper by itself.
struct WallpaperShortcutSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let theme: PlugdTheme
    @State private var ready = AutoSetup.shortcutReady

    var body: some View {
        let t = theme.forcedDark
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Wallpaper by itself").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("Make one shortcut, once. After that Plugd sets your Home and Lock Screen wallpaper itself every time you apply a theme, and swaps it when you plug in.")
                            .font(.subheadline).foregroundStyle(.white.opacity(0.7))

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
                            Step(n: 2, title: "New blank automation: Get Wallpaper (Charging), then Set Wallpaper.", detail: "Turn off Show Preview here too.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Make a second one for Is Disconnected with Get Wallpaper (Normal).", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Button { openURL(AutoSetup.automations) } label: { Label("Open Automations", systemImage: "bolt.badge.automatic.fill") }
                                .buttonStyle(SecondaryButtonStyle(theme: t))
                        }

                        Toggle(isOn: $ready) { Label("I made the shortcut", systemImage: "checkmark.seal.fill") }
                            .tint(t.accent)
                            .onChange(of: ready) { _, v in AutoSetup.shortcutReady = v }

                        Button {
                            AutoSetup.target(theme)
                            AutoSetup.shortcutReady = true; ready = true
                            openURL(AutoSetup.runURL)
                        } label: { Label("Test it now", systemImage: "play.fill") }
                        .buttonStyle(PrimaryButtonStyle(theme: t))

                        Text("Apple doesn't let any app set the wallpaper on its own. A shortcut you made is the one allowed way, and it runs with no prompts once Show Preview is off.")
                            .font(.caption).foregroundStyle(.white.opacity(0.55))
                    }
                    .foregroundStyle(.white)
                    .padding(20)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }
}

/// Icons that open the real app straight away: Shortcuts "Open App" icons.
struct ShortcutIconsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @ObservedObject var store = IconStore.shared
    let theme: PlugdTheme
    @State private var saved = 0

    var body: some View {
        let t = theme.forcedDark
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Icons with no prompt").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("These open the real app right away. No Safari, no \"Open this app?\" box. iOS only shows a small banner for a second.")
                            .font(.subheadline).foregroundStyle(.white.opacity(0.7))

                        Button { saveIcons() } label: {
                            Label(saved > 0 ? "Saved \(saved) icons to Photos" : "Save \(store.selectedApps.count) icons to Photos", systemImage: "square.and.arrow.down.fill")
                        }
                        .buttonStyle(PrimaryButtonStyle(theme: t))

                        GuideCard(title: "For each app (about 15 seconds each)") {
                            Step(n: 1, title: "Shortcuts > + > Add Action > Open App.", detail: "Tap App and pick the app.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "Tap the share button > Add to Home Screen.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Tap the small icon > Choose Photo > pick its Plugd icon.", detail: "Type the app's name, tap Add.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 4, title: "Move the old app icon to the App Library.", detail: "Hold it > Remove App > Remove from Home Screen. The app stays installed.", accent: t.accent, onAccent: t.onAccent)
                            Button { openURL(AutoSetup.newShortcut) } label: { Label("Open Shortcuts", systemImage: "square.stack.3d.up.fill") }
                                .buttonStyle(SecondaryButtonStyle(theme: t))
                        }

                        Text("Why not all at once? Only a profile can add many icons in one go, and iOS makes profile icons go through Safari with a prompt. Apple has no way for any app, WallPics included, to add Shortcuts icons for you.")
                            .font(.caption).foregroundStyle(.white.opacity(0.55))
                    }
                    .foregroundStyle(.white)
                    .padding(20)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }

    private func saveIcons() {
        let style = store.saved.style ?? theme.iconStyle
        var n = 0
        for app in store.selectedApps {
            guard let data = IconPackBuilder.png(app: app, theme: theme, style: style, custom: store.photos[app.id], monogram: store.saved.monogram),
                  let img = UIImage(data: data) else { continue }
            UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
            n += 1
        }
        saved = n
        Haptics.success()
    }
}

/// Apple only lets you add widgets by hand. This shows the fastest way.
struct WidgetGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    let theme: PlugdTheme

    var body: some View {
        let t = theme.forcedDark
        let names = HomeLayout.pick(for: t).widgetNames
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Add your widgets").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("iOS never lets an app place widgets itself, so this part is yours. It takes about 30 seconds.")
                            .font(.subheadline).foregroundStyle(.white.opacity(0.7))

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
                    .foregroundStyle(.white)
                    .padding(20)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }
}
