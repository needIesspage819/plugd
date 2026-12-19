import SwiftUI
import Photos
import UIKit

/// The steps of putting a theme on the phone, in the order the user meets them.
enum ApplyStep: String, CaseIterable, Codable {
    case theme, photos, icons, wallpaper, widgets
}

/// Where one step stands. The text says what happened, or what to tap in iOS and why.
enum StepState: Codable, Equatable {
    case waiting
    case working(String)
    case done(String)
    case needsYou(String)
    case skipped(String)
    case failed(String)

    var finished: Bool {
        switch self {
        case .done, .skipped: return true
        default: return false
        }
    }

    var isWorking: Bool {
        if case .working = self { return true }
        return false
    }

    var isNeedsYou: Bool {
        if case .needsYou = self { return true }
        return false
    }

    var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }

    var text: String? {
        switch self {
        case .waiting: return nil
        case .working(let s), .done(let s), .needsYou(let s), .skipped(let s), .failed(let s): return s
        }
    }
}

/// Choices made before setup started, carried with the saved steps.
struct ApplyOptions: Codable, Equatable {
    var includeLive: Bool
    var photoIcons: Bool
    var objectLock: Bool
    var autoWall: Bool
    // nil also covers old saved progress: never infer consent to add Home Screen copies.
    var includeLaunchers: Bool? = nil

    static func fresh(shortcutReady: Bool) -> Self {
        Self(includeLive: false, photoIcons: false, objectLock: false, autoWall: shortcutReady)
    }

    // Older progress did not record choices. Do only the basic setup on retry.
    static let legacy = Self(includeLive: false, photoIcons: false, objectLock: false, autoWall: false)
}

/// Saved after every change, so leaving for Safari, Settings or Shortcuts (even if iOS closes Plugd)
/// picks up at the same step. App-only state, so plain UserDefaults (widgets never read it).
struct ApplyProgress: Codable, Equatable {
    var themeID: String
    var states: [String: StepState] = [:]
    var options: ApplyOptions? = nil
    // Optional so progress saved by older builds still decodes.
    var confirmedPhotos: Set<ApplyPhoto>? = nil
    var installerOpened = false
    var widgetGuideSeen = false
    var updated = Date()

    static let key = "plugd.apply.progress"

    subscript(_ step: ApplyStep) -> StepState {
        get { states[step.rawValue] ?? .waiting }
        set { states[step.rawValue] = newValue }
    }

    var started: Bool { !states.isEmpty }
    var allFinished: Bool { ApplyStep.allCases.allSatisfy { self[$0].finished } }
    var hasSkippedSteps: Bool {
        ApplyStep.allCases.contains { step in
            if case .skipped = self[step] { return true }
            return false
        }
    }
    var busy: Bool { ApplyStep.allCases.contains { self[$0].isWorking } }

    func save() {
        var copy = self
        copy.updated = Date()
        if let data = try? JSONEncoder().encode(copy) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    /// An unfinished setup of this theme from the last 3 days, or nil.
    static func resume(_ themeID: String) -> ApplyProgress? {
        guard let data = UserDefaults.standard.data(forKey: key),
              var saved = try? JSONDecoder().decode(ApplyProgress.self, from: data),
              saved.themeID == themeID, saved.started, !saved.allFinished,
              Date().timeIntervalSince(saved.updated) < 3 * 86_400 else { return nil }
        // Plugd was closed mid-step: say so instead of spinning forever.
        for s in ApplyStep.allCases where saved[s].isWorking {
            saved[s] = .failed("Stopped when Plugd closed. Tap Try again.")
        }
        return saved
    }
}

/// The ordinary setup never creates app launchers or asks for Photos or Shortcuts access by itself.
/// Apple owns native icon appearance and widget placement; Plugd owns its theme and charging style.
struct ApplyAllSheet: View {
    @Environment(\.dismiss) private var dismiss
    let theme: PlugdTheme
    @State private var guide: HomeGuide?
    @State private var extras = false
    @State private var saving = false
    @State private var saved = false
    @State private var saveError: String?

    private enum HomeGuide: String, Identifiable {
        case widgets, advanced
        var id: Self { self }
    }

    var body: some View {
        if Snapshot.screen == "apply-progress" {
            AdvancedApplySheet(theme: theme)
        } else {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Active in Plugd", systemImage: "checkmark.circle.fill")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
                            Text(theme.name).font(.largeTitle.bold())
                                .accessibilityIdentifier("plugd.setup.themeStatus")
                            Text("Your apps stay where they are and open normally. No shortcut or icon pack is needed.")
                                .foregroundStyle(theme.inkSoft)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Keep your real app icons").font(.headline)
                            Text("Hold an empty spot on your Home Screen, then tap Edit → Customize. Pick Tinted or, where available, Clear. This changes existing icons without adding copies.")
                                .font(.subheadline).foregroundStyle(theme.inkSoft)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Widgets").font(.headline)
                            Text(SharedStore.group != nil
                                 ? "Widgets set to follow Plugd refresh with your theme. No need to add them again."
                                 : "If a widget shows the wrong theme, hold it, tap Edit Widget and select a built-in theme. This install may not share Plugd’s selection.")
                                .font(.subheadline).foregroundStyle(theme.inkSoft)
                            Button { guide = .widgets } label: { Label("Add or edit a widget", systemImage: "square.grid.2x2") }
                                .buttonStyle(SecondaryButtonStyle(theme: theme))
                                .accessibilityIdentifier("plugd.setup.widgets")
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Wallpaper").font(.headline)
                            Text(saved
                                 ? "In Settings → Wallpaper, tap Add New Wallpaper → Photos. Choose the saved picture and confirm."
                                 : "Save a picture if you want it. Your current wallpaper won’t change.")
                                .font(.subheadline).foregroundStyle(theme.inkSoft)
                            Button { Task { await saveWallpaper() } } label: {
                                Label(saving ? "Saving…" : (saved ? "Saved to Photos" : "Save wallpaper to Photos"),
                                      systemImage: saved ? "checkmark" : "square.and.arrow.down")
                            }
                            .buttonStyle(SecondaryButtonStyle(theme: theme))
                            .disabled(saving || saved)
                            .accessibilityIdentifier("plugd.setup.wallpaper")
                            if let saveError { Text(saveError).font(.footnote).foregroundStyle(theme.ink) }
                        }
                        DisclosureGroup(isExpanded: $extras) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Live wallpaper exports and an optional wallpaper shortcut. Icon profiles add separate launchers; they never replace installed apps.")
                                    .font(.subheadline).foregroundStyle(theme.inkSoft)
                                Button("Open advanced setup") { guide = .advanced }
                                    .accessibilityIdentifier("plugd.setup.advanced")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                        } label: {
                            Text("Advanced options").font(.headline).accessibilityIdentifier("plugd.setup.extras")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                }
                .background(theme.c0)
                .foregroundStyle(theme.ink)
                .tint(theme.accent)
                .navigationTitle("Home Screen")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.accessibilityIdentifier("plugd.setup.done")
                    }
                }
                .sheet(item: $guide) { g in
                    switch g {
                    case .widgets: WidgetGuideSheet(theme: theme)
                    case .advanced: AdvancedApplySheet(theme: theme)
                    }
                }
            }
            .preferredColorScheme(theme.scheme)
        }
    }

    @MainActor private func saveWallpaper() async {
        guard !saving, !saved else { return }
        saving = true
        defer { saving = false }
        saveError = nil
        do {
            try await WallpaperMaker.save(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: 0))
            saved = true
            Haptics.success()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

/// One tap prepares the theme, charging screen and Photos; opening the icon installer is a separate choice. Each step Apple
/// keeps for the user is shown with what to tap and why. Progress survives leaving the app.
struct AdvancedApplySheet: View {
    @EnvironmentObject var app: AppState
    @ObservedObject var store = IconStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    let theme: PlugdTheme

    @State private var flow: ApplyProgress
    @State private var resumed: Bool
    @State private var choices: ApplyOptions
    @State private var showSetupOptions = false
    @State private var liveProgress = 0.0
    @State private var guide: Guide?
    @State private var away = false

    enum Guide: String, Identifiable { case wallpaper, icons, widgets, automations; var id: String { rawValue } }

    init(theme: PlugdTheme) {
        self.theme = theme
        let saved: ApplyProgress? = Snapshot.screen == "apply-progress" ? Self.demo(theme) : ApplyProgress.resume(theme.id)
        _flow = State(initialValue: saved ?? ApplyProgress(themeID: theme.id))
        _resumed = State(initialValue: saved != nil)
        let initialChoices = saved?.options ?? (saved == nil ? ApplyOptions.fresh(shortcutReady: AutoSetup.shortcutReady) : .legacy)
        _choices = State(initialValue: initialChoices)
    }

    private var hasObject: Bool { Cutouts.image(theme, 1) != nil }
    private var apps: [CatalogApp] { store.selectedApps }
    /// First step that still needs something.
    private var next: ApplyStep? { ApplyStep.allCases.first { !flow[$0].finished } }

    var body: some View {
        let t = theme
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ThemeArt(theme: t).opacity(0.25).blur(radius: 50).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header(t)
                        if !flow.started { setupOptions(t) }
                        stepsCard(t)
                        if flow.allFinished { automationsCard(t) }
                        Text(IconProfileHelp.removePack)
                            .font(.caption).foregroundStyle(t.ink.opacity(0.55))
                    }
                    .foregroundStyle(t.ink)
                    .padding(20)
                }
            }
            .safeAreaInset(edge: .bottom) { primary(t) }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !flow.allFinished { Button("Close") { dismiss() } }
                }
            }
            .sheet(item: $guide, onDismiss: { guideClosed() }) { g in
                switch g {
                case .wallpaper: WallpaperShortcutSheet(theme: theme)
                case .icons: ShortcutIconsSheet(theme: theme)
                case .widgets: WidgetGuideSheet(theme: theme)
                case .automations: AutomationsSheet(theme: theme)
                }
            }
        }
        .preferredColorScheme(theme.scheme)
        .onReceive(NotificationCenter.default.publisher(for: .plugdWallpaperSet)) { n in
            guard flow[.wallpaper].isWorking else { return }
            switch AutoSetup.callback(n.object as? URL) {
            case .ok:
                mark(.wallpaper, .done("Set on your Home and Lock Screen by your shortcut."))
            case .error:
                AutoSetup.shortcutReady = false
                wallFallback("Shortcuts couldn't run \"\(AutoSetup.shortcutName)\". Check its name in Shortcuts.")
            case .cancel:
                wallFallback("The shortcut was stopped.")
            }
        }
        .onChange(of: phase) { _, ph in
            if ph == .background { away = true }
            guard ph == .active, away else { return }
            away = false
            if flow[.wallpaper].isWorking {
                // Back with no word from Shortcuts (edited, or closed by hand): don't hang on a spinner.
                Task {
                    try? await Task.sleep(for: .seconds(2))
                    if flow[.wallpaper].isWorking { wallFallback("No word back from Shortcuts.") }
                }
            }
            // Back from Settings after turning on Photos: try again by itself.
            if flow[.photos].isNeedsYou { Task { await savePhotos() } }
        }
    }

    // MARK: - Pieces

    private func header(_ t: PlugdTheme) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(setupTitle)
                .font(.system(size: 26, weight: .bold, design: t.fontDesign))
            Text(subtitle).font(.subheadline).foregroundStyle(t.ink.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var setupTitle: String {
        guard flow.allFinished else { return "Put \(theme.name) on your phone" }
        return flow.hasSkippedSteps ? "Setup finished with skipped steps" : "Setup complete"
    }

    private var subtitle: String {
        if flow.allFinished {
            if flow.hasSkippedSteps { return "\(theme.name) is active in Plugd. You can set up anything you skipped later." }
            return "\(theme.name) is active in Plugd. The checklist shows what was done and what you confirmed."
        }
        if resumed { return "Picking up where you left off. Progress is saved, so leave Plugd whenever Apple needs you." }
        if flow.started { return "Plugd does what it can. Steps marked Needs you are ones Apple only lets you do." }
        return "One tap does Plugd's part. Then Apple asks you to confirm a few things, about a minute in all."
    }

    private func stepsCard(_ t: PlugdTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(ApplyStep.allCases, id: \.self) { s in
                stepRow(s, t)
                if s != .widgets {
                    Rectangle().fill(t.ink.opacity(0.08)).frame(height: 1).padding(.leading, 40)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(t.ink.opacity(0.07)))
    }

    private func stepRow(_ s: ApplyStep, _ t: PlugdTheme) -> some View {
        let st = flow[s]
        let showBar = s == .photos && st.isWorking && choices.includeLive
        return HStack(alignment: .top, spacing: 12) {
            statusIcon(st, t)
                .frame(width: 28, height: 28)
                .accessibilityLabel(badge(st))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(title(s)).font(.system(size: 15, weight: .semibold))
                    Spacer(minLength: 0)
                    Text(badge(st)).font(.caption.weight(.semibold)).foregroundStyle(badgeColor(st, t))
                }
                Text(st.text ?? waitingText(s))
                    .font(.footnote).foregroundStyle(t.ink.opacity(0.65))
                    .fixedSize(horizontal: false, vertical: true)
                if showBar { ProgressView(value: liveProgress).tint(t.accent) }
                extras(s, st, t)
            }
        }
        .padding(.vertical, 12)
    }

    @ViewBuilder private func statusIcon(_ st: StepState, _ t: PlugdTheme) -> some View {
        switch st {
        case .waiting: Image(systemName: "circle").font(.system(size: 22)).foregroundStyle(t.ink.opacity(0.3))
        case .working: ProgressView().tint(t.accent)
        case .done: Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(t.accent)
        case .needsYou: Image(systemName: "hand.tap.fill").font(.system(size: 19)).foregroundStyle(Color.orange)
        case .skipped: Image(systemName: "minus.circle").font(.system(size: 22)).foregroundStyle(t.ink.opacity(0.4))
        case .failed: Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 19)).foregroundStyle(Color.red)
        }
    }

    private func badge(_ st: StepState) -> String {
        switch st {
        case .waiting: return "To do"
        case .working: return "Working"
        case .done: return "Done"
        case .needsYou: return "Needs you"
        case .skipped: return "Skipped"
        case .failed: return "Didn't work"
        }
    }

    private func badgeColor(_ st: StepState, _ t: PlugdTheme) -> Color {
        switch st {
        case .done: return t.accent
        case .needsYou: return .orange
        case .failed: return .red
        default: return t.ink.opacity(0.5)
        }
    }

    private func title(_ s: ApplyStep) -> String {
        switch s {
        case .theme: return "Theme and charging screen"
        case .photos: return "Pictures to Photos"
        case .icons: return "Optional launcher copies"
        case .wallpaper: return "Wallpaper"
        case .widgets: return "Widgets"
        }
    }

    private func waitingText(_ s: ApplyStep) -> String {
        switch s {
        case .theme:
            return "Charging screen (\(theme.chargeStyle.label)), widgets and app colors."
        case .photos:
            var parts: [String] = choices.autoWall ? [] : ["the wallpaper"]
            if choices.objectLock && hasObject { parts.append("the floating object Lock Screen") }
            if choices.includeLive { parts.append("a live Lock Screen") }
            if parts.isEmpty { return "Nothing to save, your shortcut sets the wallpaper." }
            return "Saves \(Self.list(parts)) so you can pick them."
        case .icons:
            return choices.includeLaunchers == true ? "Only for apps you selected. This creates extra icons that may open Safari first." : "Off. Your original icons stay in place."
        case .wallpaper:
            if choices.autoWall { return "Your \"\(AutoSetup.shortcutName)\" shortcut sets Home and Lock Screen, no taps." }
            return "Apple doesn't let apps set your wallpaper, so you pick it from Photos. About 15 seconds."
        case .widgets:
            return "Add widgets manually from the iPhone Home Screen."
        }
    }

    /// Small secondary actions under a step. The main next step is always the big button at the bottom.
    @ViewBuilder private func extras(_ s: ApplyStep, _ st: StepState, _ t: PlugdTheme) -> some View {
        if s == .icons && !store.missingApps.isEmpty && !st.finished {
            Text("Left out \(store.missingApps.count) apps that aren't on this phone.")
                .font(.caption).foregroundStyle(t.ink.opacity(0.5))
        }
        if s != .theme && (st.isNeedsYou || st.isFailed) {
            HStack(spacing: 16) {
                if s == .icons && flow.installerOpened { link("Open installer again", t) { openInstaller() } }
                if s == .icons && !flow.installerOpened { link("Use Shortcuts instead", t) { openGuide(.icons) } }
                if s == .wallpaper && !choices.autoWall { link("Set it for me next time", t) { openGuide(.wallpaper) } }
                if s == .wallpaper && st.isFailed { link("Open Settings", t) { openSettings() } }
                if s == .widgets && flow.widgetGuideSeen { link("Show me again", t) { openGuide(.widgets) } }
                if s == .photos && st.isNeedsYou { link("Try again", t) { Task { await savePhotos() } } }
                link("Skip", t) { skip(s) }
            }
        }
    }

    private func link(_ label: String, _ t: PlugdTheme, _ action: @escaping () -> Void) -> some View {
        Button(label) { Haptics.tap(); action() }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(t.accent)
            .buttonStyle(.plain)
            .padding(.vertical, 4)
    }

    private func setupOptions(_ t: PlugdTheme) -> some View {
        DisclosureGroup(isExpanded: $showSetupOptions) {
            options(t)
                .padding(.top, 12)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Setup options").font(.headline)
                Text("Optional: wallpaper, Live Photo and icon style")
                    .font(.footnote)
                    .foregroundStyle(t.inkSoft)
            }
            .accessibilityElement(children: .combine)
        }
        .tint(t.accent)
        .padding(16)
        .background(t.ink.opacity(0.07), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func options(_ t: PlugdTheme) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $choices.autoWall) { Label("Set the wallpaper for me (Shortcuts)", systemImage: "wand.and.rays") }
                .onChange(of: choices.autoWall) { _, v in if v && !AutoSetup.shortcutReady { guide = .wallpaper; choices.autoWall = false } }
            Toggle(isOn: $choices.includeLive) { Label("Also save a live Lock Screen (\(theme.liveScene.label))", systemImage: "livephoto") }
            if hasObject {
                Toggle(isOn: $choices.objectLock) { Label("Also save the floating object Lock Screen", systemImage: "cube.transparent") }
            }
            if !apps.isEmpty {
                Toggle(isOn: Binding(get: { choices.includeLaunchers == true },
                                     set: { choices.includeLaunchers = $0 })) {
                    Label("Also add \(apps.count) extra launcher copies", systemImage: "square.grid.2x2")
                }
                Text("These leave the originals in place and may ask to open the app via Safari.")
                    .font(.footnote).foregroundStyle(t.inkSoft)
            }
            if choices.includeLaunchers == true && IconPack.hasPhotos(theme) {
                Toggle(isOn: $choices.photoIcons) { Label("Use real photo icons", systemImage: "photo.on.rectangle") }
            }
        }
        .tint(t.accent)
    }

    private func automationsCard(_ t: PlugdTheme) -> some View {
        let done = AutomationsSheet.items.filter { $0.track.lastSeen != nil }.count
        return Button { openGuide(.automations) } label: {
            HStack(spacing: 12) {
                Image(systemName: "bolt.badge.automatic.fill").font(.system(size: 20, weight: .semibold)).foregroundStyle(t.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Extra: automations").font(.system(size: 15, weight: .semibold))
                    Text("\(done) of \(AutomationsSheet.items.count) running: charger swap, theme of the day, Focus.")
                        .font(.footnote).foregroundStyle(t.ink.opacity(0.6)).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(t.ink.opacity(0.5))
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(t.ink.opacity(0.07)))
        }
        .buttonStyle(PressStyle())
    }

    // MARK: - The one next step

    private struct NextAction {
        let title: String
        let symbol: String
        let run: () -> Void
    }

    private var nextAction: NextAction {
        if !flow.started { return NextAction(title: "Start setup", symbol: "wand.and.stars", run: { run() }) }
        if flow.busy { return NextAction(title: "Working…", symbol: "hourglass", run: {}) }
        guard let s = next else { return NextAction(title: "Done", symbol: "checkmark", run: { dismiss() }) }
        if flow[s].isFailed { return NextAction(title: "Try again", symbol: "arrow.clockwise", run: { retry(s) }) }
        switch s {
        case .theme:
            return NextAction(title: "Try again", symbol: "arrow.clockwise", run: { run() })
        case .photos:
            return NextAction(title: "Open Settings", symbol: "gear", run: { openSettings() })
        case .icons:
            if choices.includeLaunchers != true { return NextAction(title: "Keep original icons", symbol: "checkmark", run: { skip(.icons) }) }
            if flow.installerOpened {
                return NextAction(title: "I installed the icons", symbol: "checkmark.circle", run: {
                    mark(.icons, .done("You confirmed that you installed the icon profile."))
                })
            }
            return NextAction(title: "Add \(apps.count) launcher copies", symbol: "square.grid.2x2", run: { openInstaller() })
        case .wallpaper:
            return NextAction(title: "My wallpaper is on", symbol: "checkmark.circle", run: {
                mark(.wallpaper, .done("You confirmed that you set the wallpaper."))
            })
        case .widgets:
            if flow.widgetGuideSeen {
                return NextAction(title: "Widgets added", symbol: "checkmark.circle", run: {
                    mark(.widgets, .done("You confirmed that you added widgets."))
                    Haptics.success()
                })
            }
            return NextAction(title: "Show me how to add widgets", symbol: "square.grid.2x2", run: { openGuide(.widgets) })
        }
    }

    private func primary(_ t: PlugdTheme) -> some View {
        let a = nextAction
        let fade: Color = t.c0
        return Button { Haptics.tap(.medium); a.run() } label: { Label(a.title, systemImage: a.symbol) }
            .buttonStyle(PrimaryButtonStyle(theme: t, big: true))
            .disabled(flow.busy)
            .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 6)
            .background(LinearGradient(colors: [fade.opacity(0), fade], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    // MARK: - Work

    private func mark(_ s: ApplyStep, _ st: StepState) {
        flow[s] = st
        flow.save()
    }

    private func skip(_ s: ApplyStep) {
        let why: String
        switch s {
        case .theme: why = "Skipped."
        case .photos: why = "Skipped. Save wallpapers any time from the Walls tab."
        case .icons: why = "Skipped. Install icons any time from the Icons tab."
        case .wallpaper: why = "Skipped. Your old wallpaper stays."
        case .widgets: why = "Skipped. The widget guide is in the Icons tab too."
        }
        mark(s, .skipped(why))
    }

    private func run() {
        guard !flow.busy else { return }
        resumed = false
        flow.options = choices
        app.apply(theme)
        if choices.includeLaunchers == true && IconPack.hasPhotos(theme) {
            store.saved.style = choices.photoIcons ? .photo : .theme
        }
        AutoSetup.target(theme)
        mark(.theme, .done("\(theme.name) is active in Plugd. Charging style: \(theme.chargeStyle.label)."))
        if choices.includeLaunchers != true {
            mark(.icons, .skipped("Your original app icons stay in place."))
        } else if ProfileServer.isSimulator {
            mark(.icons, .skipped(ProfileServer.simulatorNote))
        } else if apps.isEmpty {
            mark(.icons, .skipped("No launchers selected. Your real apps stay unchanged."))
        } else {
            mark(.icons, .needsYou("Optional: these are extra launcher icons, not replacements. They may open Safari first."))
        }
        mark(.widgets, .needsYou(Self.widgetsHow(theme)))
        if !choices.autoWall { mark(.wallpaper, .needsYou(Self.wallHow(object: choices.objectLock && hasObject))) }
        Task {
            await savePhotos()
            if choices.autoWall { runShortcut() }
        }
    }

    private func retry(_ s: ApplyStep) {
        switch s {
        case .theme: run()
        case .photos: Task { await savePhotos() }
        case .icons: openInstaller()
        case .wallpaper:
            if choices.autoWall && AutoSetup.shortcutReady { runShortcut() }
            else if choices.autoWall { wallFallback("The wallpaper shortcut isn't ready.") }
            else { mark(.wallpaper, .needsYou(Self.wallHow(object: choices.objectLock && hasObject))) }
        case .widgets: mark(.widgets, .needsYou(Self.widgetsHow(theme)))
        }
    }

    /// Asks for Photos access first, so a denied permission shows up instead of failing silently.
    private func photosAllowed() async -> Bool {
        var s = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if s == .notDetermined { s = await PHPhotoLibrary.requestAuthorization(for: .addOnly) }
        return s == .authorized || s == .limited
    }

    private func savePhotos() async {
        guard !flow[.photos].isWorking else { return }
        let still = !choices.autoWall
        let object = choices.objectLock && hasObject
        guard still || object || choices.includeLive else {
            mark(.photos, .skipped("Nothing to save, your shortcut sets the wallpaper."))
            return
        }
        mark(.photos, .working("Checking Photos access…"))
        let allowed = await photosAllowed()
        guard allowed else {
            mark(.photos, .needsYou("Plugd can't add to Photos. Tap Open Settings, then Photos, pick Add Photos Only, and come back."))
            return
        }
        var requested: [ApplyPhoto] = []
        if still { requested.append(.wallpaper) }
        if object { requested.append(.objectLock) }
        if choices.includeLive { requested.append(.liveLock) }

        let result = await ApplyPhoto.save(requested, confirmed: flow.confirmedPhotos ?? []) { photo in
            mark(.photos, .working("Saving \(photo.title)…"))
            switch photo {
            case .wallpaper:
                try await WallpaperMaker.save(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: 0))
            case .objectLock:
                try await WallpaperMaker.save(
                    WallSpec(themeID: theme.id, style: theme.wallStyle, variant: ThemeArt.objectLock),
                    WallSpec(themeID: theme.id, style: theme.wallStyle, variant: ThemeArt.objectDepth)
                )
            case .liveLock:
                liveProgress = 0
                try await LiveExporter.export(theme.liveScene, theme: theme, kind: .livePhoto, object: object) { v in liveProgress = v }
            }
        } didSave: { confirmed in
            flow.confirmedPhotos = confirmed
            flow.save()
        }

        let saved = requested.filter(result.confirmed.contains).map(\.title)
        let summary = saved.isEmpty ? "" : "Saved \(Self.list(saved)) to Photos."
        if let failure = result.failures.first {
            let missing = Self.list(result.failures.map { $0.photo.title })
            let details = "Couldn't save \(missing). \(failure.message)"
            mark(.photos, .failed([summary, details].filter { !$0.isEmpty }.joined(separator: " ")))
        } else {
            mark(.photos, .done(summary))
        }
    }

    private func runShortcut() {
        mark(.wallpaper, .working("Running your \"\(AutoSetup.shortcutName)\" shortcut…"))
        openURL(AutoSetup.runURL) { opened in
            if !opened { wallFallback("Couldn't open Shortcuts.") }
        }
    }

    /// The shortcut didn't set the wallpaper: save it to Photos and hand that step to the user.
    private func wallFallback(_ why: String) {
        mark(.wallpaper, .working("Saving the wallpaper to Photos instead…"))
        Task {
            do {
                if flow.confirmedPhotos?.contains(.wallpaper) != true {
                    try await WallpaperMaker.save(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: 0))
                    flow.confirmedPhotos = (flow.confirmedPhotos ?? []).union([.wallpaper])
                }
                mark(.wallpaper, .needsYou(why + " The wallpaper is in Photos instead. " + Self.wallHow(object: choices.objectLock && hasObject)))
            } catch {
                mark(.wallpaper, .failed(why + " Couldn't save the wallpaper to Photos. " + error.localizedDescription))
            }
        }
    }

    private func openInstaller() {
        guard choices.includeLaunchers == true, !apps.isEmpty else {
            mark(.icons, .skipped("Your original app icons stay in place."))
            return
        }
        if ProfileServer.isSimulator {
            mark(.icons, .skipped(ProfileServer.simulatorNote))
            return
        }
        flow.installerOpened = false
        mark(.icons, .working("Building \(apps.count) icons…"))
        Task {
            guard let data = await IconPackBuilder.build(apps: apps, theme: theme, store: store, fullScreen: false) else {
                mark(.icons, .failed("Couldn't build the icons."))
                return
            }
            guard let url = await ProfileServer.shared.serve(data) else {
                mark(.icons, .failed("Couldn't start the installer on this phone."))
                return
            }
            openURL(url) { opened in
                flow.installerOpened = opened
                if opened {
                    mark(.icons, .needsYou(Self.iconsHow))
                } else {
                    mark(.icons, .failed("Your browser didn’t open the installer. Tap Try again or Skip."))
                }
            }
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    private func openGuide(_ g: Guide) {
        if g == .widgets {
            flow.widgetGuideSeen = true
            flow.save()
        }
        guide = g
    }

    private func guideClosed() {
        if !flow.started { choices.autoWall = AutoSetup.shortcutReady }
    }

    // MARK: - Words

    static let iconsHow = "Allow the profile download in your browser. " + IconProfileHelp.finishSetup

    static func wallHow(object: Bool) -> String {
        let base = "Hold the Lock Screen, tap +, then Photos. Pick the Plugd picture, tap Add, then Set as Wallpaper Pair."
        if !object { return base }
        return base + " For the floating object one, tap ... and turn on Depth Effect so it floats over the clock."
    }

    static func widgetsHow(_ t: PlugdTheme) -> String {
        let names = HomeLayout.pick(for: t).widgetGuideNames
        let add = names.isEmpty ? "" : " For this preview, start with \(list(names))."
        return "Hold the Home Screen, tap Edit, then Add Widget, and search Plugd.\(add) Hold each widget and tap Edit Widget. \(WidgetGuideSheet.themeHint(t))"
    }

    static func list(_ items: [String]) -> String {
        guard items.count > 1, let last = items.last else { return items.joined() }
        return items.dropLast().joined(separator: ", ") + " and " + last
    }

    /// Mid-flow state for the "apply-progress" screenshot.
    static func demo(_ t: PlugdTheme) -> ApplyProgress {
        var d = ApplyProgress(themeID: t.id)
        d[.theme] = .done("\(t.name) is active in Plugd. Charging style: \(t.chargeStyle.label).")
        d[.photos] = .done("Saved the wallpaper and a live Lock Screen to Photos.")
        d[.icons] = .needsYou(iconsHow)
        d[.wallpaper] = .needsYou(wallHow(object: false))
        d[.widgets] = .needsYou(widgetsHow(t))
        d.installerOpened = true
        return d
    }
}
