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
                            Step(n: 2, title: "Search Plugd, add Get Wallpaper. Leave it on Normal.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Search Set Wallpaper and add it. Pick Lock Screen and Home Screen.", detail: "Tap the arrow on it and turn off Show Preview, so it never asks.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 4, title: "Name it exactly: \(AutoSetup.shortcutName)", detail: "Tap the name at the top. Then tap Done.", accent: t.accent, onAccent: t.onAccent)
                            Button { openURL(AutoSetup.newShortcut) } label: { Label("Open Shortcuts", systemImage: "square.stack.3d.up.fill") }
                                .buttonStyle(SecondaryButtonStyle(theme: t))
                        }

                        GuideCard(title: "2. Swap on the charger (optional)") {
                            Step(n: 1, title: "Shortcuts > Automation > + > Charger.", detail: "Pick Is Connected, then Run Immediately.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "Add Plugd Plugged In, then Set Wallpaper.", detail: "Turn off Show Preview here too. It also starts the Lock Screen charge timer.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Make a second one for Is Disconnected: Plugd Unplugged, then Set Wallpaper.", detail: "", accent: t.accent, onAccent: t.onAccent)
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

extension IconStore {
    /// Artwork for Shortcuts does not depend on how (or whether) a Web Clip URL resolves.
    var shortcutArtworkApps: [CatalogApp] {
        saved.selected.compactMap { app($0) }
    }
}

/// Prepare artwork and open Apple's editor. The user chooses the app and adds the shortcut.
struct ShortcutIconsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @ObservedObject var store = IconStore.shared
    let theme: PlugdTheme
    @State private var pickedID = ""
    @State private var savedIDs: Set<String> = []
    @State private var saving = false
    @State private var note: String?
    @State private var saveError: String?
    @State private var needsPhotos = false

    private var apps: [CatalogApp] { store.shortcutArtworkApps }
    private var picked: CatalogApp? { apps.first { $0.id == pickedID } ?? apps.first }
    private var unsaved: [CatalogApp] { apps.filter { !savedIDs.contains($0.id) } }
    // Bound one Photos transaction so a very large explicit selection stays usable.
    private var nextBatch: [CatalogApp] { Array(unsaved.prefix(24)) }
    private var style: IconStyle { store.saved.style ?? theme.iconStyle }

    var body: some View {
        let t = theme
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("App shortcuts").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                            .accessibilityIdentifier("plugd.shortcuts.guide")
                        Text("Use Apple’s Open App action to open the real app instead of a Safari link. iOS may briefly show Shortcuts. Your original icons stay put.")
                            .font(.subheadline).foregroundStyle(t.ink.opacity(0.75))

                        if let app = picked {
                            artwork(app)
                        } else {
                            Text("Pick an icon in the Icons tab first. Nothing has been added to your Home Screen.")
                                .font(.footnote).foregroundStyle(t.ink.opacity(0.75))
                        }

                        GuideCard(title: "2. Finish in Shortcuts") {
                            Step(n: 1, title: "Add the Open App action.", detail: "In the action, tap App and pick \(picked?.name ?? "the app"). Don’t use Open URLs.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "Open Details > Add to Home Screen.", detail: "Tap the preview icon > Choose Photo, pick your Plugd image, then name it and tap Add.", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Test the new icon.", detail: "If it opens the app, you can hide the original with Remove App > Remove from Home Screen. Do not choose Delete App.", accent: t.accent, onAccent: t.onAccent)
                        }

                        if let note {
                            Text(note).font(.footnote).foregroundStyle(t.ink)
                        }
                        if let saveError {
                            Text(saveError).font(.footnote).foregroundStyle(.red)
                        }
                        if needsPhotos {
                            Button {
                                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                            } label: {
                                Label("Open Plugd settings", systemImage: "gear")
                            }
                            .buttonStyle(SecondaryButtonStyle(theme: t))
                        }

                        Text("Repeat for the apps you want. Only you can add the shortcuts and decide where they go.")
                            .font(.caption).foregroundStyle(t.ink.opacity(0.65))
                        DisclosureGroup("Remove old Plugd web clips") {
                            Text(IconProfileHelp.removePack).font(.footnote)
                        }
                    }
                    .foregroundStyle(t.ink)
                    .padding(20)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .disabled(saving)
                }
            }
        }
        .interactiveDismissDisabled(saving)
        .preferredColorScheme(t.scheme)
    }

    private func artwork(_ app: CatalogApp) -> some View {
        let t = theme
        let alreadySaved = savedIDs.contains(app.id)
        return GuideCard(title: "1. Pick the artwork") {
            if apps.count > 1 {
                Picker("App artwork", selection: Binding(get: { picked?.id ?? "" }, set: { pickedID = $0 })) {
                    ForEach(apps) { a in Text(a.name).tag(a.id) }
                }
                .disabled(saving)
            }
            HStack(spacing: 12) {
                ThemedIcon(app: app, theme: t, style: style, size: 54, custom: store.photos[app.id], monogram: store.saved.monogram)
                    .accessibilityHidden(true)
                Text(app.name).font(.headline)
            }
            Button {
                if alreadySaved { openEditor() }
                else { Task { await saveIcons([app], thenOpen: true) } }
            } label: {
                Label(saving ? "Saving…" : (alreadySaved ? "Open new shortcut" : "Save icon & open Shortcuts"), systemImage: "square.stack.3d.up.fill")
            }
            .buttonStyle(PrimaryButtonStyle(theme: t))
            .disabled(saving)
            .accessibilityIdentifier("plugd.shortcuts.saveAndOpen")

            if nextBatch.count > 1 {
                Button {
                    Task { await saveIcons(nextBatch, thenOpen: false) }
                } label: {
                    Label("Save \(nextBatch.count) icons to Photos", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(SecondaryButtonStyle(theme: t))
                .disabled(saving)
                .accessibilityIdentifier("plugd.shortcuts.saveAll")
            }
        }
    }

    private func openEditor() {
        openURL(AutoSetup.newShortcut) { opened in
            if !opened {
                saveError = "The icon is in Photos. Open the Shortcuts app and tap + to finish."
            }
        }
    }

    /// Counts saved images only after the Photos transaction actually succeeds.
    @MainActor
    private func saveIcons(_ choices: [CatalogApp], thenOpen: Bool) async {
        guard !saving, !choices.isEmpty else { return }
        saving = true
        defer { saving = false }
        note = nil
        saveError = nil
        needsPhotos = false

        var status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined { status = await PHPhotoLibrary.requestAuthorization(for: .addOnly) }
        guard status == .authorized || status == .limited else {
            needsPhotos = true
            saveError = "Plugd can’t add to Photos. In Settings, allow Plugd to add photos, then try again."
            return
        }

        let photos = choices.compactMap { app in
            IconPackBuilder.png(app: app, theme: theme, style: style, custom: store.photos[app.id], monogram: store.saved.monogram)
        }
        guard photos.count == choices.count else {
            saveError = "Couldn’t make all the chosen icons. Try saving one icon at a time."
            return
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                for data in photos {
                    PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
                }
            }
        } catch {
            saveError = "Photos didn’t save the icons. Check access and available storage, then try again."
            return
        }

        savedIDs.formUnion(choices.map(\.id))
        note = choices.count == 1 ? "Saved \(choices[0].name)’s icon to Photos." : "Saved \(choices.count) icon photos."
        Haptics.success()
        if thenOpen { openEditor() }
    }
}

/// Apple only lets you add widgets by hand. This shows the fastest way.
struct WidgetGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    let theme: PlugdTheme

    var body: some View {
        let t = theme
        let layout = HomeLayout.pick(for: t)
        let names = layout.widgetGuideNames
        let framedSticker = layout.usesSecondLookSticker && (!t.isCustom || SharedStore.group != nil) && Cutouts.image(t, 3) != nil
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Add your widgets").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("Add a widget once. With Theme left unset, it follows the theme you pick in Plugd when sharing is available.")
                            .font(.subheadline).foregroundStyle(t.ink.opacity(0.7))

                        GuideCard(title: "Quick add") {
                            Text("Hold the real Plugd app icon and tap a widget size if you see one. This turns that icon into a widget. To keep the icon too, use Add Widget below.")
                                .font(.subheadline)
                        }

                        GuideCard(title: "Add Widget") {
                            Step(n: 1, title: "Hold an empty spot on the Home Screen until icons wiggle.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "Tap Edit (top left) > Add Widget.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 3, title: "Search Plugd. Swipe to the suggested size, then tap Add Widget.", detail: names.isEmpty ? "" : "For this preview, start with \(names.joined(separator: ", ")).", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 4, title: "To pin a theme, hold the widget and tap Edit Widget.", detail: Self.themeHint(t) + (framedSticker ? " For the framed Sticker, turn on Second look." : ""), accent: t.accent, onAccent: t.onAccent)
                        }
                        GuideCard(title: "Lock Screen") {
                            Step(n: 1, title: "Hold the Lock Screen > Customize > Lock Screen.", detail: "", accent: t.accent, onAccent: t.onAccent)
                            Step(n: 2, title: "Tap the box under the clock > search Plugd.", detail: "Add Battery for the percentage. The charge countdown is Plugd’s separate Live Activity timer, not an addable widget.", accent: t.accent, onAccent: t.onAccent)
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

    static func themeHint(_ t: PlugdTheme) -> String {
        if t.isCustom {
            if SharedStore.group == nil {
                return "This install can’t share custom themes with widgets. Choose a built-in theme instead."
            }
            return "Leave Theme unset to follow Plugd, or choose \(t.name) to keep this look. If your custom theme is missing, choose a built-in theme instead."
        }
        return SharedStore.group != nil
            ? "Leave Theme unset to follow Plugd, or choose \(t.name) to keep this look."
            : "This install may not share Plugd’s current theme. Choose \(t.name) directly in the widget."
    }
}

/// Status of every automation: has it really run, and how to make it. iOS gives apps no way
/// to read or make your automations, so a row ticks itself the first time its Plugd action runs.
struct AutomationsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    let theme: PlugdTheme
    @State private var open: AutoTrack?
    @State private var refresh = 0
    @State private var testNote: String?

    struct Item {
        let track: AutoTrack, title: String, what: String, symbol: String, setup: URL, steps: [String]
    }

    static let items: [Item] = [
        Item(track: .wallpaperShortcut, title: "Wallpaper shortcut", what: "Do it all sets your Home and Lock Screen with no taps.",
             symbol: "wand.and.rays", setup: AutoSetup.newShortcut,
             steps: ["Tap Open Shortcuts below. It opens a new shortcut.",
                     "Search Plugd, add Get Wallpaper. Leave it on Normal.",
                     "Add Set Wallpaper, pick Lock Screen and Home Screen, tap its arrow and turn off Show Preview.",
                     "Name it exactly \(AutoSetup.shortcutName), tap Done."]),
        Item(track: .chargerOn, title: "When you plug in", what: "Charging wallpaper, plus charge % and time to full on the Lock Screen.",
             symbol: "bolt.fill", setup: AutoSetup.automations,
             steps: ["Shortcuts > Automation > + > Charger > Is Connected > Run Immediately.",
                     "Add Plugd Plugged In. Want a different look while charging? Pick a Charging theme.",
                     "Add Set Wallpaper, pick Lock Screen and Home Screen, turn off Show Preview."]),
        Item(track: .chargeTimer, title: "Lock Screen charge timer", what: "Battery % and time to full on the Lock Screen and Dynamic Island.",
             symbol: "lock.iphone", setup: AutoSetup.automations,
             steps: ["Already using Plugd Plugged In and Plugd Unplugged? Leave their timer options on. No extra automations needed.",
                     "Timer only: use Start Charge Timer (under Plugd) for Charger › Is Connected.",
                     "Use End Charge Timer (under Plugd) for Charger › Is Disconnected. Set both to Run Immediately."]),
        Item(track: .chargerOff, title: "When you unplug", what: "Ends the timer, puts your theme and normal wallpaper back.",
             symbol: "bolt.slash.fill", setup: AutoSetup.automations,
             steps: ["Shortcuts > Automation > + > Charger > Is Disconnected > Run Immediately.",
                     "Add Plugd Unplugged, then Set Wallpaper (Lock and Home, Show Preview off)."]),
        Item(track: .chargingScreen, title: "Charging animation", what: "Opens Plugd's charging show when you plug in.",
             symbol: "battery.100percent.bolt", setup: AutoSetup.automations,
             steps: ["Open your Charger › Is Connected automation or create one. For a new automation, select Run Immediately, tap Next and start with a blank automation.",
                     "Add Show Charging Screen under Plugd. It works alone or at the end of your existing actions.",
                     "Test while your iPhone is unlocked. This opens the app, not a Lock Screen animation."]),
        Item(track: .daily, title: "Theme of the day", what: "A new favorite each morning, or one per part of the day.",
             symbol: "calendar", setup: AutoSetup.automations,
             steps: ["Shortcuts > Automation > + > Time of Day > 7:00 AM, Daily > Run Immediately.",
                     "Add Plugd Theme of the Day, then Set Wallpaper (Show Preview off).",
                     "One per part of the day? Use Plugd Theme for Time of Day instead, pick 4 themes, and make an automation at 5 AM, 12 PM, 5 PM and 9 PM."]),
        Item(track: .setTheme, title: "Theme per Focus", what: "Work, Sleep or Gym each get their own look.",
             symbol: "moon.fill", setup: AutoSetup.automations,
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
                        Text("iOS doesn't let apps make automations, so you make each one once in Shortcuts. It takes about a minute. Plugd ticks it here the first time it runs.")
                            .font(.footnote).foregroundStyle(t.ink.opacity(0.65))
                            .fixedSize(horizontal: false, vertical: true)

                        ForEach(Self.items, id: \.track) { item in row(item, t) }

                        Text("In each automation, turn off Notify When Run to hide the banner.")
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
        .onAppear { seedSnapshot() }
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

    /// CI shot: show a mix of done and to-do rows.
    private func seedSnapshot() {
        if open == nil { open = Self.items.first(where: { $0.track.lastSeen == nil })?.track }
        guard Snapshot.screen == "automations" else { return }
        AutoTrack.wallpaperShortcut.mark(Date().addingTimeInterval(-3 * 3600))
        AutoTrack.chargerOn.mark(Date().addingTimeInterval(-40 * 60))
        AutoTrack.chargeTimer.mark(Date().addingTimeInterval(-40 * 60))
        open = .chargerOff
        refresh += 1
    }

    /// Plain-word status under the title.
    private func status(_ item: Item) -> String {
        guard let seen = item.track.lastSeen else { return item.what }
        let ago = seen.formatted(.relative(presentation: .named))
        if item.track == .daily, Date().timeIntervalSince(seen) > 2 * 86_400 {
            return "Last ran \(ago). Check it's still on in Shortcuts."
        }
        return "Ran \(ago)"
    }

    /// Something on the phone that stops this automation working even when it runs.
    private func warning(_ item: Item) -> String? {
        guard item.track == .chargeTimer || item.track == .chargerOn else { return nil }
        if !LiveActivityManager.enabled { return "Live Activities are off for Plugd. Turn them on in Settings > Plugd." }
        if !AppState.shared.liveActivity { return "Live Activity timer is off in Plugd's Charge tab." }
        return nil
    }

    private func row(_ item: Item, _ t: PlugdTheme) -> some View {
        let seen = item.track.lastSeen
        let isOpen = open == item.track
        let warn = warning(item)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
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
                            Text(status(item))
                                .font(.footnote).foregroundStyle(t.ink.opacity(0.6))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if seen == nil && !isOpen {
                    Button {
                        withAnimation(.spring(duration: 0.3)) { open = item.track }
                    } label: {
                        Text("Set up").font(.system(size: 13, weight: .bold))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(Capsule().fill(t.accent)).foregroundStyle(t.onAccent)
                    }
                    .buttonStyle(PressStyle())
                } else {
                    Image(systemName: "chevron.down").font(.footnote.weight(.bold))
                        .rotationEffect(.degrees(isOpen ? 180 : 0)).foregroundStyle(t.ink.opacity(0.5))
                }
            }

            if let warn {
                Label(warn, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold)).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if isOpen {
                ForEach(Array(item.steps.enumerated()), id: \.offset) { i, step in
                    Step(n: i + 1, title: step, detail: "", accent: t.accent, onAccent: t.onAccent)
                }
                Button { openURL(item.setup) } label: { Label("Open Shortcuts", systemImage: "square.stack.3d.up.fill") }
                    .buttonStyle(PrimaryButtonStyle(theme: t))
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
