import SwiftUI

/// One tap puts a whole theme on the phone: sets it in Plugd, saves the wallpaper,
/// and opens the icon installer. Lists the exact Apple prompts that follow.
struct ApplyAllSheet: View {
    @EnvironmentObject var app: AppState
    @ObservedObject var store = IconStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    let theme: PlugdTheme

    @State private var includeLive = true
    @State private var photoIcons = true
    @State private var objectLock = true
    @State private var stage = 0          // 0 ready, 1 working, 2 done
    @State private var progress = 0.0
    @State private var note = ""
    @State private var error: String?
    @State private var guide: Guide?
    @State private var autoWall = AutoSetup.shortcutReady
    @State private var waitingForWall = false
    @State private var installerOpened = false
    @State private var away = false            // left the app (Shortcuts or Safari) since the last step
    @State private var widgetsShown = false

    enum Guide: String, Identifiable { case wallpaper, icons, widgets, automations; var id: String { rawValue } }

    private var hasObject: Bool { Cutouts.image(theme, 1) != nil }
    private var apps: [CatalogApp] { store.selectedApps.isEmpty ? PreviewApps.list : store.selectedApps }

    var body: some View {
        let t = theme
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ThemeArt(theme: theme).opacity(0.25).blur(radius: 50).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Put \(theme.name) on your phone").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("One tap does the work. Apple then asks you to confirm the icons, that part takes about 20 seconds.")
                            .font(.subheadline).foregroundStyle(theme.ink.opacity(0.7))

                        VStack(alignment: .leading, spacing: 12) {
                            row(done: stage > 0, "Theme set in Plugd", "Charging screen, widgets and app colors.")
                            row(done: stage == 2, autoWall ? "Wallpaper set by your shortcut" : "Wallpaper saved to Photos",
                                autoWall ? "Home and Lock Screen, no taps." : (hasObject ? "Plus the floating object Lock Screen and a Live Photo if on." : "Plus a Live Photo version if on."))
                            row(done: installerOpened, "\(apps.count) icons ready to install", "Opens Apple's installer in Safari.")
                            row(done: widgetsShown, "Widgets", "When you're back, the 30-second guide opens. Apple only lets you place widgets by hand.")
                        }
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(theme.ink.opacity(0.07)))

                        Toggle(isOn: $autoWall) {
                            Label("Set the wallpaper for me (Shortcuts)", systemImage: "wand.and.rays")
                        }
                        .tint(t.accent)
                        .onChange(of: autoWall) { _, v in if v && !AutoSetup.shortcutReady { guide = .wallpaper; autoWall = false } }
                        Toggle(isOn: $includeLive) {
                            Label("Also save a live Lock Screen (\(theme.liveScene.label))", systemImage: "livephoto")
                        }
                        .tint(t.accent)
                        if hasObject {
                            Toggle(isOn: $objectLock) { Label("Also save the floating object Lock Screen", systemImage: "cube.transparent") }
                                .tint(t.accent)
                        }
                        if IconPack.hasPhotos(theme) {
                            Toggle(isOn: $photoIcons) { Label("Use real photo icons", systemImage: "photo.on.rectangle") }
                                .tint(t.accent)
                        }

                        if stage == 1 {
                            VStack(alignment: .leading, spacing: 6) {
                                ProgressView(value: progress).tint(t.accent)
                                Text(note).font(.footnote).foregroundStyle(theme.ink.opacity(0.75))
                            }
                        }
                        if let error { Text(error).font(.footnote).foregroundStyle(.red) }

                        Button { run() } label: {
                            Label(stage == 2 ? "Open installer again" : "Do it all", systemImage: "wand.and.stars")
                        }
                        .buttonStyle(PrimaryButtonStyle(theme: t))
                        .disabled(stage == 1)

                        HStack(spacing: 10) {
                            guideButton("Auto wallpaper", "wand.and.rays", .wallpaper, t)
                            guideButton("No-prompt icons", "app.badge.checkmark", .icons, t)
                            guideButton("Widgets", "square.grid.2x2", .widgets, t)
                        }

                        automationsCard(t)

                        if !store.missingApps.isEmpty {
                            Text("Skipped \(store.missingApps.count) apps that aren't on this phone: \(store.missingApps.prefix(4).map { $0.name }.joined(separator: ", "))\(store.missingApps.count > 4 ? "…" : "").")
                                .font(.footnote).foregroundStyle(theme.ink.opacity(0.6))
                        }

                        promptsCard(t)
                    }
                    .foregroundStyle(theme.ink)
                    .padding(20)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .sheet(item: $guide, onDismiss: { autoWall = AutoSetup.shortcutReady }) { g in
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
            guard waitingForWall else { return }
            switch AutoSetup.callback(n.object as? URL) {
            case .ok:
                waitingForWall = false
                note = "Wallpaper set. Opening icon installer…"
                openInstaller()
            case .error:
                AutoSetup.shortcutReady = false
                autoWall = false
                wallFallback("Shortcuts couldn't run \"\(AutoSetup.shortcutName)\". Saved the wallpaper to Photos instead.")
            case .cancel:
                wallFallback("The shortcut was stopped. Saved the wallpaper to Photos instead.")
            }
        }
        .onChange(of: phase) { _, p in
            if p == .background { away = true }
            guard p == .active, away else { return }
            away = false
            if waitingForWall {
                // No callback came (shortcut edited, Shortcuts closed by hand): don't leave the flow stuck.
                Task {
                    try? await Task.sleep(for: .seconds(2))
                    guard waitingForWall else { return }
                    waitingForWall = false
                    note = "Back from Shortcuts. Opening icon installer…"
                    openInstaller()
                }
            } else if installerOpened && !widgetsShown && guide == nil {
                widgetsShown = true
                note = "Icons done? Last step: widgets."
                guide = .widgets
            }
        }
    }

    /// The shortcut didn't set the wallpaper: save it to Photos and carry on to the icons.
    private func wallFallback(_ message: String) {
        waitingForWall = false
        _ = WallpaperMaker.save(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: 0))
        error = message
        note = "Opening icon installer…"
        openInstaller()
    }

    private func automationsCard(_ t: PlugdTheme) -> some View {
        let done = AutomationsSheet.items.filter { $0.track.lastSeen != nil }.count
        return Button { guide = .automations } label: {
            HStack(spacing: 12) {
                Image(systemName: "bolt.badge.automatic.fill").font(.system(size: 20, weight: .semibold)).foregroundStyle(t.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Automations").font(.system(size: 15, weight: .semibold))
                    Text("\(done) of \(AutomationsSheet.items.count) running: charger swap, theme of the day, Focus.")
                        .font(.footnote).foregroundStyle(theme.ink.opacity(0.6)).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(theme.ink.opacity(0.5))
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(theme.ink.opacity(0.07)))
        }
        .buttonStyle(PressStyle())
    }

    private func guideButton(_ title: String, _ symbol: String, _ g: Guide, _ t: PlugdTheme) -> some View {
        Button { guide = g } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 18, weight: .semibold))
                Text(title).font(.system(size: 12, weight: .semibold)).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(theme.ink.opacity(0.09)))
        }
        .buttonStyle(PressStyle())
    }

    private func row(done: Bool, _ title: String, _ sub: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20)).foregroundStyle(done ? theme.accent : theme.ink.opacity(0.4))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(sub).font(.footnote).foregroundStyle(theme.ink.opacity(0.6))
            }
        }
    }

    private func promptsCard(_ t: PlugdTheme) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What Apple will show you").font(.headline)
            prompt(1, "Safari: \"This website is trying to download a configuration profile.\"", "Tap Allow, then Close.")
            prompt(2, "Open Settings. Tap \"Profile Downloaded\" at the top.", "Tap Install, enter your passcode, tap Install again.")
            prompt(3, "Tap Done.", "Your new icons are on the Home Screen.")
            prompt(4, "Wallpaper: hold the Lock Screen, tap + then Photos.", "Pick a Plugd picture, tap Add. For the high object one, tap ... and turn on Depth Effect so it floats over the clock.")
            prompt(5, "Widgets: hold the Home Screen, tap Edit, then Add Widget.",
                   "Search Plugd. To match the preview, add: \(HomeLayout.pick(for: t).widgetNames.joined(separator: ", ")). Then hold each one, tap Edit Widget and pick this theme.")
            Text("Remove all icons at once any time: Settings > General > VPN & Device Management.")
                .font(.caption).foregroundStyle(theme.ink.opacity(0.55))
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(theme.ink.opacity(0.07)))
    }

    private func prompt(_ n: Int, _ title: String, _ action: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)").font(.system(size: 13, weight: .bold)).frame(width: 24, height: 24)
                .background(Circle().fill(theme.accent)).foregroundStyle(theme.onAccent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                Text(action).font(.footnote).foregroundStyle(theme.ink.opacity(0.65))
            }
        }
    }

    private func run() {
        error = nil
        if stage == 2 { openInstaller(); return }
        stage = 1; progress = 0.05; note = "Setting theme…"
        Haptics.tap(.medium)
        app.apply(theme)
        if photoIcons, IconPack.hasPhotos(theme) { store.saved.style = .photo }
        if store.selectedApps.isEmpty { for a in apps { store.toggle(a.id) } }
        AutoSetup.target(theme)
        Task {
            note = "Saving wallpaper…"
            if !autoWall { _ = WallpaperMaker.save(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: 0)) }
            if objectLock, hasObject {
                note = "Saving floating object Lock Screen…"
                _ = WallpaperMaker.save(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: ThemeArt.objectLock))
                _ = WallpaperMaker.save(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: ThemeArt.objectDepth))
            }
            progress = 0.2
            if includeLive {
                note = "Making live Lock Screen…"
                do {
                    try await LiveExporter.export(theme.liveScene, theme: theme, kind: .livePhoto, object: objectLock && hasObject) { p in progress = 0.2 + p * 0.7 }
                } catch { self.error = error.localizedDescription }
            }
            progress = 1
            stage = 2
            Haptics.success()
            if autoWall {
                // The shortcut sets the wallpaper, brings you back, then the icon installer opens.
                note = "Setting wallpaper…"
                waitingForWall = true
                openURL(AutoSetup.runURL) { opened in
                    if !opened { wallFallback("Couldn't open Shortcuts. Saved the wallpaper to Photos instead.") }
                }
            } else {
                note = "Opening icon installer…"
                openInstaller()
            }
        }
    }

    private func openInstaller() {
        if ProfileServer.isSimulator { error = ProfileServer.simulatorNote; return }
        Task {
            guard let data = await IconPackBuilder.build(apps: apps, theme: theme, store: store, fullScreen: false) else {
                error = "Couldn't build the icons. Try again from the Icons tab."
                return
            }
            guard let url = await ProfileServer.shared.serve(data) else {
                error = "Couldn't start the icon installer. Tap again, or use Save in the Icons tab."
                return
            }
            installerOpened = true
            openURL(url)
        }
    }
}
