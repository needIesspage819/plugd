import SwiftUI

/// Row of live screens for the Walls tab.
struct LiveRow: View {
    @EnvironmentObject var state: AppState
    @Binding var open: LiveScene?

    var body: some View {
        let t = state.theme
        let first = t.liveScene
        let scenes = [first] + LiveScene.allCases.filter { $0 != first }
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Live screens", systemImage: "sparkles")
                    .font(.system(size: 17, weight: .bold, design: t.fontDesign))
                    .foregroundStyle(t.ink)
                Spacer()
                Text("\(scenes.count) animated")
                    .font(.system(size: 13, design: t.fontDesign)).foregroundStyle(t.inkSoft)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(scenes) { s in
                        Button { Haptics.tap(); open = s } label: { LiveTile(scene: s, theme: t, badge: s == first ? "For \(t.name)" : nil) }
                            .buttonStyle(PressStyle())
                    }
                }
            }
            .scrollClipDisabled()
        }
    }
}

struct LiveTile: View {
    let scene: LiveScene
    let theme: PlugdTheme
    var badge: String? = nil
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LiveSceneView(scene: scene, theme: theme, fps: 20)
            LinearGradient(colors: [.clear, .black.opacity(0.5)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 2) {
                if let badge {
                    Text(badge).font(.system(size: 10, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 3)
                        .background(Capsule().fill(theme.accent)).foregroundStyle(theme.onAccent)
                }
                Label(scene.label, systemImage: scene.symbol).font(.system(size: 13, weight: .semibold, design: theme.fontDesign))
            }
            .foregroundStyle(.white)
            .padding(10)
        }
        .frame(width: 128, height: 128 * 19.5 / 9)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
    }
}

/// Full-screen live preview with Lock Screen on top and save buttons.
struct LiveDetail: View {
    @EnvironmentObject var state: AppState
    let scene: LiveScene
    @Environment(\.dismiss) private var dismiss
    @State private var themeID: String = ""
    @State private var lockMode = true
    @State private var working = false
    @State private var progress = 0.0
    @State private var showHow = false
    @State private var floatObject = true
    @State private var popSubject = true
    @State private var canPop = false

    private var hasObject: Bool { Cutouts.image(theme, 1) != nil }
    private var theme: PlugdTheme { ThemeLibrary.theme(id: themeID.isEmpty ? state.themeID : themeID, custom: state.customThemes) }

    var body: some View {
        let t = theme
        ZStack {
            LiveSceneView(scene: scene, theme: t, object: floatObject && hasObject, depth: popSubject && !(floatObject && hasObject)).ignoresSafeArea()
            if lockMode { LockScreenMock(theme: t, showActivity: false) } else { HomeScreenMock(theme: t, showWallpaper: false) }
            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).frame(width: 40, height: 40)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .accessibilityLabel("Close")
                    Spacer()
                    Picker("", selection: $lockMode) { Text("Lock").tag(true); Text("Home").tag(false) }
                        .pickerStyle(.segmented).frame(width: 150)
                }
                .padding(.horizontal, 20)
                Spacer()
                VStack(spacing: 12) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(state.allThemes.prefix(40)) { th in
                                Button { Haptics.select(); themeID = th.id } label: {
                                    Circle().fill(LinearGradient(colors: [th.c2, th.accent], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 30, height: 30)
                                        .overlay(Circle().strokeBorder(.white, lineWidth: th.id == t.id ? 2.5 : 0))
                                }
                                .accessibilityLabel(th.name)
                            }
                        }
                        .padding(.horizontal, 2)
                    }
                    if hasObject && !working {
                        Toggle(isOn: $floatObject) { Label("Float \(t.name)'s object", systemImage: "cube.transparent") }
                            .tint(t.accent).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    }
                    if canPop && !working && !(floatObject && hasObject) {
                        Toggle(isOn: $popSubject) { Label("Pop the subject out (effect goes behind it)", systemImage: "square.3.layers.3d.top.filled") }
                            .tint(t.accent).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    }
                    if working {
                        VStack(spacing: 6) {
                            ProgressView(value: progress).tint(t.accent)
                            Text("Making your live screen… \(Int(progress * 100))%").font(.footnote).foregroundStyle(.white.opacity(0.8))
                        }
                        .padding(.vertical, 6)
                    } else {
                        Button { run(.livePhoto) } label: { Label("Save Live Photo", systemImage: "livephoto") }
                            .buttonStyle(PrimaryButtonStyle(theme: t))
                        HStack(spacing: 10) {
                            Button { run(.video) } label: { Label("Save video", systemImage: "film") }
                                .buttonStyle(SecondaryButtonStyle(theme: t.forcedDark))
                            Button { showHow = true } label: { Label("How to set", systemImage: "questionmark.circle") }
                                .buttonStyle(SecondaryButtonStyle(theme: t.forcedDark))
                        }
                    }
                }
                .padding(16)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
                .environment(\.colorScheme, .dark)
            }
            if let toast = state.toast { VStack { ToastView(theme: t, text: toast).padding(.top, 70); Spacer() } }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showHow) { LiveHowTo(theme: t).presentationDetents([.medium]) }
        .task(id: t.id) { canPop = false; canPop = await DepthLift.prepare(t) }
    }

    private func run(_ kind: LiveExporter.Kind) {
        working = true; progress = 0
        Task {
            do {
                try await LiveExporter.export(scene, theme: theme, kind: kind, object: floatObject && hasObject,
                                             depth: popSubject && canPop && !(floatObject && hasObject)) { p in progress = p }
                Haptics.success()
                state.flash(kind == .livePhoto ? "Live Photo saved to Photos" : "Video saved to Photos")
            } catch {
                state.flash(error.localizedDescription)
            }
            working = false
        }
    }
}

private struct LiveHowTo: View {
    let theme: PlugdTheme
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Set a live Lock Screen").font(.title3.bold())
            step(1, "Tap Save Live Photo. It goes to your Photos.")
            step(2, "Hold your Lock Screen, tap +, then tap Photos.")
            step(3, "Pick the Live Photo. Make sure the Live Photo button (circle icon) is on.")
            step(4, "Tap Add. It moves each time you wake your phone.")
            Text("Tip: Charging switches to a live background on its own when \"Live background\" is on in Charge.")
                .font(.footnote).foregroundStyle(.secondary)
            Spacer()
        }
        .padding(24)
    }
    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)").font(.headline).frame(width: 28, height: 28).background(Circle().fill(theme.accent)).foregroundStyle(theme.onAccent)
            Text(text).font(.body)
        }
    }
}
