import SwiftUI

/// One tap puts a whole theme on the phone: sets it in Plugd, saves the wallpaper,
/// and opens the icon installer. Lists the exact Apple prompts that follow.
struct ApplyAllSheet: View {
    @EnvironmentObject var app: AppState
    @ObservedObject var store = IconStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let theme: PlugdTheme

    @State private var includeLive = true
    @State private var photoIcons = true
    @State private var objectLock = true
    @State private var stage = 0          // 0 ready, 1 working, 2 done
    @State private var progress = 0.0
    @State private var note = ""
    @State private var error: String?

    private var hasObject: Bool { Cutouts.image(theme, 1) != nil }
    private var apps: [CatalogApp] { store.selectedApps.isEmpty ? PreviewApps.list : store.selectedApps }

    var body: some View {
        let t = theme.forcedDark
        NavigationStack {
            ZStack {
                t.c0.ignoresSafeArea()
                ThemeArt(theme: theme).opacity(0.25).blur(radius: 50).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Put \(theme.name) on your phone").font(.system(size: 26, weight: .bold, design: t.fontDesign))
                        Text("One tap does the work. Apple then asks you to confirm the icons, that part takes about 20 seconds.")
                            .font(.subheadline).foregroundStyle(.white.opacity(0.7))

                        VStack(alignment: .leading, spacing: 12) {
                            row(done: stage > 0, "Theme set in Plugd", "Charging screen, widgets and app colors.")
                            row(done: stage == 2, "Wallpaper saved to Photos", hasObject ? "Plus the floating object Lock Screen and a Live Photo if on." : "Plus a Live Photo version if on.")
                            row(done: stage == 2, "\(apps.count) icons ready to install", "Opens Apple's installer in Safari.")
                        }
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white.opacity(0.07)))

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
                                Text(note).font(.footnote).foregroundStyle(.white.opacity(0.75))
                            }
                        }
                        if let error { Text(error).font(.footnote).foregroundStyle(.red) }

                        Button { run() } label: {
                            Label(stage == 2 ? "Open installer again" : "Do it all", systemImage: "wand.and.stars")
                        }
                        .buttonStyle(PrimaryButtonStyle(theme: t))
                        .disabled(stage == 1)

                        promptsCard(t)
                    }
                    .foregroundStyle(.white)
                    .padding(20)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }

    private func row(done: Bool, _ title: String, _ sub: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20)).foregroundStyle(done ? theme.accent : .white.opacity(0.4))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(sub).font(.footnote).foregroundStyle(.white.opacity(0.6))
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
                .font(.caption).foregroundStyle(.white.opacity(0.55))
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white.opacity(0.07)))
    }

    private func prompt(_ n: Int, _ title: String, _ action: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)").font(.system(size: 13, weight: .bold)).frame(width: 24, height: 24)
                .background(Circle().fill(theme.accent)).foregroundStyle(theme.onAccent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                Text(action).font(.footnote).foregroundStyle(.white.opacity(0.65))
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
        Task {
            note = "Saving wallpaper…"
            _ = WallpaperMaker.save(WallSpec(themeID: theme.id, style: theme.wallStyle, variant: 0))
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
            progress = 1; note = "Opening icon installer…"
            stage = 2
            Haptics.success()
            openInstaller()
        }
    }

    private func openInstaller() {
        if ProfileServer.isSimulator { error = ProfileServer.simulatorNote; return }
        guard let data = IconPackBuilder.build(apps: apps, theme: theme, store: store, fullScreen: false) else {
            error = "Couldn't build the icons. Try again from the Icons tab."
            return
        }
        Task {
            guard let url = await ProfileServer.shared.serve(data) else {
                error = "Couldn't start the icon installer. Tap again, or use Save in the Icons tab."
                return
            }
            openURL(url)
        }
    }
}
