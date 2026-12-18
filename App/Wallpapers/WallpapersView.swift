import SwiftUI
import Photos
import UIKit

/// One wallpaper: a theme, an art style and a layout number.
struct WallSpec: Codable, Hashable, Identifiable {
    var themeID: String
    var style: WallStyle
    var variant: Int
    var id: String { "\(themeID)-\(style.rawValue)-\(variant)" }
}

@MainActor
enum WallpaperMaker {
    @MainActor static var screen: UIScreen? {
        (UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)?.screen
    }

    static var screenSize: CGSize {
        let b = screen?.bounds.size ?? .zero
        return b.width > 0 ? b : CGSize(width: 393, height: 852)
    }

    static func image(_ spec: WallSpec, size: CGSize? = nil) -> UIImage? {
        let theme = ThemeLibrary.theme(id: spec.themeID, custom: AppState.shared.customThemes)
        let s = size ?? screenSize
        let view = ThemeArt(theme: theme, style: spec.style, variant: spec.variant).frame(width: s.width, height: s.height)
        let r = ImageRenderer(content: view)
        r.scale = screen?.scale ?? 3
        return r.uiImage
    }

    enum SaveError: LocalizedError {
        case accessDenied, renderFailed

        var errorDescription: String? {
            switch self {
            case .accessDenied: return "Plugd can't add to Photos. Allow Plugd to add photos in Settings."
            case .renderFailed: return "Couldn't make the wallpaper."
            }
        }
    }

    // Wait for Photos to commit the whole batch before telling the caller it saved.
    static func save(_ specs: WallSpec...) async throws {
        var status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined { status = await PHPhotoLibrary.requestAuthorization(for: .addOnly) }
        guard status == .authorized || status == .limited else { throw SaveError.accessDenied }
        let images = try specs.map { spec in
            guard let image = Self.image(spec) else { throw SaveError.renderFailed }
            return image
        }
        try await PHPhotoLibrary.shared().performChanges {
            for image in images { PHAssetChangeRequest.creationRequestForAsset(from: image) }
        }
    }

    // The wallpapers Shortcuts uses for normal and charging.
    static func stored(_ key: String) -> WallSpec? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WallSpec.self, from: data)
    }
    static func decode(_ data: Data?) -> WallSpec? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(WallSpec.self, from: data)
    }
    static func store(_ spec: WallSpec, key: String) {
        if let data = try? JSONEncoder().encode(spec) { UserDefaults.standard.set(data, forKey: key) }
    }
    static let normalKey = "plugd.wall.normal"
    static let chargingKey = "plugd.wall.charging"
}

/// The two wallpapers Shortcuts switches between.
enum WallSlot: String, Identifiable {
    case normal, charging
    var id: String { rawValue }
    var key: String { self == .normal ? WallpaperMaker.normalKey : WallpaperMaker.chargingKey }
    var title: String { self == .normal ? "Normal" : "Charging" }
    var symbol: String { self == .normal ? "iphone" : "bolt.fill" }
}

struct WallpapersView: View {
    @EnvironmentObject var state: AppState
    @State private var style: WallStyle? = nil
    @State private var open: WallSpec?
    @State private var showAllThemes = false
    @State private var showGuide = false
    @State private var openLive: LiveScene?
    @State private var showStudio = false
    @State private var pickSlot: WallSlot?
    // Same keys as WallpaperMaker.normalKey / chargingKey; read here so the pair card updates when they change.
    @AppStorage("plugd.wall.normal") private var normalData: Data?
    @AppStorage("plugd.wall.charging") private var chargingData: Data?

    private var theme: PlugdTheme { state.theme }
    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    private var specs: [WallSpec] {
        let themes = showAllThemes ? state.allThemes : [theme]
        var out: [WallSpec] = []
        for t in themes {
            if t.hasPhotos && style == nil {
                let n = showAllThemes ? 1 : max(1, t.wallPhotos.count)
                for v in 0..<n { out.append(WallSpec(themeID: t.id, style: t.wallStyle, variant: v)) }
                if !showAllThemes, Cutouts.image(t, 1) != nil {
                    out.append(WallSpec(themeID: t.id, style: t.wallStyle, variant: ThemeArt.objectLock))
                    out.append(WallSpec(themeID: t.id, style: t.wallStyle, variant: ThemeArt.objectDepth))
                }
                continue
            }
            if style == nil, !showAllThemes, Cutouts.image(t, 1) != nil {
                out.append(WallSpec(themeID: t.id, style: t.wallStyle, variant: ThemeArt.objectLock))
                out.append(WallSpec(themeID: t.id, style: t.wallStyle, variant: ThemeArt.objectDepth))
            }
            let styles = style.map { [$0] } ?? WallStyle.allCases
            for s in styles {
                let variants = showAllThemes ? [0] : [0, 1, 2]
                for v in variants { out.append(WallSpec(themeID: t.id, style: s, variant: v)) }
            }
        }
        return out
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground(theme: theme)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ScreenTitle(theme: theme, title: "Wallpapers", subtitle: showAllThemes ? "Every theme" : "Made for \(theme.name)")
                        HStack(spacing: 8) {
                            Chip(theme: theme, label: theme.name, selected: !showAllThemes) { showAllThemes = false }
                            Chip(theme: theme, label: "All themes", selected: showAllThemes) { showAllThemes = true }
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Chip(theme: theme, label: "All styles", selected: style == nil) { style = nil }
                                ForEach(WallStyle.allCases) { s in
                                    Chip(theme: theme, label: s.label, selected: style == s) { style = s }
                                }
                            }
                        }
                        hero
                        studioCard
                        LiveRow(open: $openLive)
                        chargingSwitchCard
                        if specs.count > Self.heroCount {
                            Text("More wallpapers")
                                .font(.system(size: 17, weight: .bold, design: theme.fontDesign))
                                .foregroundStyle(theme.ink)
                        }
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(Array(specs.dropFirst(Self.heroCount))) { spec in
                                Button { Haptics.tap(); open = spec } label: { WallTile(spec: spec) }
                                    .buttonStyle(PressStyle())
                            }
                        }
                        Spacer(minLength: 30)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
            }
            .fullScreenCover(item: $open) { spec in WallpaperDetail(spec: spec).environmentObject(state) }
            .fullScreenCover(item: $openLive) { s in LiveDetail(scene: s).environmentObject(state) }
            .sheet(isPresented: $showGuide) { AutomationGuide(kind: .wallpaper).environmentObject(state) }
            .sheet(item: $pickSlot) { slot in WallPairPicker(slot: slot, specs: specs).environmentObject(state) }
            .fullScreenCover(isPresented: $showStudio) { ObjectStudio().environmentObject(state) }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                if Snapshot.screen == "live-detail" && openLive == nil { openLive = theme.liveScene }
                if Snapshot.screen == "object-studio" { showStudio = true }
                if Snapshot.screen == "wall-detail" && open == nil {
                    open = WallSpec(themeID: theme.id, style: theme.wallStyle, variant: 0)
                }
            }
        }
        .tint(theme.accent)
    }

    private var studioCard: some View {
        Button { Haptics.tap(); showStudio = true } label: {
            HStack(spacing: 14) {
                ZStack {
                    if let bg = theme.wallPhoto(0) {
                        Image(uiImage: bg).resizable().scaledToFill().blur(radius: 4)
                    } else { theme.accent }
                    if let obj = Cutouts.trimmed(theme, 1) {
                        Image(uiImage: obj).resizable().scaledToFit().padding(6)
                            .shadow(color: .black.opacity(0.5), radius: 5, y: 3)
                    }
                }
                .frame(width: 64, height: 100)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Object Studio")
                        .font(.system(size: 18, weight: .bold, design: theme.fontDesign))
                        .foregroundStyle(theme.ink)
                    Text("Lift anyone or anything out of a photo and make it float on your wallpaper. Save it as a sticker too.")
                        .font(.system(size: 13, design: theme.fontDesign))
                        .foregroundStyle(theme.inkSoft)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(theme.inkSoft)
            }
            .card(theme)
        }
        .buttonStyle(PressStyle())
    }

    private static let heroCount = 6

    /// The first wallpapers, big and as a real Lock Screen, swipe through.
    private var hero: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 14) {
                ForEach(Array(specs.prefix(Self.heroCount))) { spec in
                    Button { Haptics.tap(); open = spec } label: { WallLockTile(spec: spec, width: 232) }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Open \(spec.style.label) wallpaper")
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }

    private func defaultSpec(_ slot: WallSlot) -> WallSpec {
        // Same fallback Shortcuts' Get Wallpaper uses when nothing is picked.
        WallSpec(themeID: theme.id, style: theme.wallStyle, variant: slot == .charging ? 1 : 0)
    }

    private var chargingSwitchCard: some View {
        let normal = WallpaperMaker.decode(normalData) ?? defaultSpec(.normal)
        let charging = WallpaperMaker.decode(chargingData) ?? defaultSpec(.charging)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                IconBadge(theme: theme, symbol: "bolt.badge.clock.fill")
                Text("Wallpaper switch when charging")
                    .font(.system(size: 16, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(theme.ink)
                Spacer(minLength: 0)
                Button {
                    Haptics.select()
                    WallpaperMaker.store(charging, key: WallpaperMaker.normalKey)
                    WallpaperMaker.store(normal, key: WallpaperMaker.chargingKey)
                } label: {
                    Image(systemName: "arrow.left.arrow.right").font(.system(size: 15, weight: .bold))
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(theme.ink.opacity(0.08)))
                        .hitTarget()
                }
                .accessibilityLabel("Swap normal and charging")
            }
            HStack(alignment: .top, spacing: 14) {
                pairSlot(.normal, normal)
                pairSlot(.charging, charging)
            }
            HStack(spacing: 10) {
                Button {
                    Task {
                        do {
                            try await WallpaperMaker.save(normal, charging)
                            Haptics.success(); state.flash("Saved both to Photos")
                        } catch { state.flash(error.localizedDescription) }
                    }
                } label: { Label("Save both", systemImage: "square.and.arrow.down") }
                    .buttonStyle(SecondaryButtonStyle(theme: theme))
                Button { Haptics.tap(); showGuide = true } label: { Label("Auto switch", systemImage: "bolt.fill") }
                    .buttonStyle(SecondaryButtonStyle(theme: theme))
            }
        }
        .card(theme)
    }

    private func pairSlot(_ slot: WallSlot, _ spec: WallSpec) -> some View {
        Button { Haptics.tap(); pickSlot = slot } label: {
            VStack(spacing: 8) {
                WallLockTile(spec: spec, width: 128, shadow: false)
                Label(slot.title, systemImage: slot.symbol)
                    .font(.system(size: 14, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(theme.ink)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Change the \(slot.title.lowercased()) wallpaper")
    }
}

/// A wallpaper drawn as a real Lock Screen: date and clock on top (the depth wallpaper shows its own clock behind the object).
struct WallLockTile: View {
    @EnvironmentObject var state: AppState
    let spec: WallSpec
    var width: CGFloat
    var shadow = true

    var body: some View {
        let t = ThemeLibrary.theme(id: spec.themeID, custom: state.customThemes)
        let depth = spec.variant == ThemeArt.objectDepth
        let r = width * 0.14
        ZStack {
            ThemeArt(theme: t, style: spec.style, variant: depth ? ThemeArt.objectDepthPreview : spec.variant)
            if !depth {
                LockScreenMock(theme: t, showActivity: false, wallpaperVariant: spec.style == t.wallStyle ? spec.variant : nil)
            }
        }
        .frame(width: width, height: width * 19.5 / 9)
        .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(shadow ? 0.35 : 0), radius: 14, y: 8)
    }
}

/// Pick the normal or the charging wallpaper.
struct WallPairPicker: View {
    @EnvironmentObject var state: AppState
    let slot: WallSlot
    let specs: [WallSpec]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground(theme: state.theme)
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(specs) { spec in
                            Button {
                                WallpaperMaker.store(spec, key: slot.key)
                                Haptics.success()
                                dismiss()
                            } label: { WallTile(spec: spec) }
                                .buttonStyle(PressStyle())
                                .accessibilityLabel("Use \(spec.style.label) as \(slot.title.lowercased()) wallpaper")
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("\(slot.title) wallpaper")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .tint(state.theme.accent)
        .preferredColorScheme(state.theme.scheme)
    }
}

struct WallTile: View {
    @EnvironmentObject var state: AppState
    let spec: WallSpec
    var body: some View {
        let t = ThemeLibrary.theme(id: spec.themeID, custom: state.customThemes)
        ZStack(alignment: .bottomLeading) {
            ThemeArt(theme: t, style: spec.style, variant: spec.variant)
            VStack(alignment: .leading, spacing: 0) {
                Text(spec.style.label).font(.system(size: 13, weight: .semibold, design: t.fontDesign))
                if spec.themeID != state.themeID { Text(t.name).font(.system(size: 11, design: t.fontDesign)).opacity(0.8) }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.45), radius: 6)
            .padding(10)
        }
        .aspectRatio(9.0 / 19.5, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
    }
}

struct WallpaperDetail: View {
    @EnvironmentObject var state: AppState
    let spec: WallSpec
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lockMode = true
    @State private var rendered: UIImage?
    @State private var depthGuide = Snapshot.screen == "wall-detail"
    @State private var showLive = false

    var body: some View {
        let t = ThemeLibrary.theme(id: spec.themeID, custom: state.customThemes)
        ZStack {
            ThemeArt(theme: t, style: spec.style, variant: spec.variant).ignoresSafeArea()
            if lockMode {
                // Guide goes under the clock, so the time stays crisp white over the band.
                if depthGuide { DepthGuide() }
                LockScreenMock(theme: t, showActivity: !depthGuide, wallpaperVariant: spec.style == t.wallStyle ? spec.variant : nil)
            } else {
                HomeScreenMock(theme: t, showWallpaper: false)
            }
            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).frame(width: 40, height: 40)
                            .background(.ultraThinMaterial, in: Circle())
                            .hitTarget()
                    }
                    .accessibilityLabel("Close")
                    if let img = rendered {
                        ShareLink(item: Image(uiImage: img), preview: SharePreview("Plugd wallpaper", image: Image(uiImage: img))) {
                            Image(systemName: "square.and.arrow.up").font(.system(size: 16, weight: .bold)).frame(width: 40, height: 40)
                                .background(.ultraThinMaterial, in: Circle())
                                .hitTarget()
                        }
                        .accessibilityLabel("Share wallpaper")
                    }
                    Spacer()
                    Picker("", selection: $lockMode) {
                        Text("Lock").tag(true)
                        Text("Home").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                    .accessibilityLabel("Preview")
                }
                .padding(.horizontal, 20)
                Spacer()
                VStack(spacing: 10) {
                    if lockMode {
                        Toggle(isOn: $depthGuide.animation(Animation.select(reduceMotion))) {
                            Label("Depth Effect guide", systemImage: "square.3.layers.3d.top.filled")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .tint(t.accent)
                        .foregroundStyle(.white)
                        if depthGuide {
                            Text("Saved at your screen's exact size, so iOS won't crop it. Let the subject's top reach into the lower half of the clock. If depth won't turn on, remove the Lock Screen widgets.")
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.8))
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    Button {
                        Task {
                            do {
                                try await WallpaperMaker.save(spec)
                                Haptics.success(); state.flash("Saved to Photos")
                            } catch { state.flash(error.localizedDescription) }
                        }
                    } label: { Label("Save to Photos", systemImage: "square.and.arrow.down") }
                        .buttonStyle(PrimaryButtonStyle(theme: t))
                    HStack(spacing: 10) {
                        Button {
                            WallpaperMaker.store(spec, key: WallpaperMaker.normalKey); Haptics.success(); state.flash("Set as normal wallpaper")
                        } label: { Label("Use normally", systemImage: "iphone") }
                            .buttonStyle(SecondaryButtonStyle(theme: t.forcedDark))
                        Button {
                            WallpaperMaker.store(spec, key: WallpaperMaker.chargingKey); Haptics.success(); state.flash("Set as charging wallpaper")
                        } label: { Label("Use when charging", systemImage: "bolt.fill") }
                            .buttonStyle(SecondaryButtonStyle(theme: t.forcedDark))
                    }
                    .environment(\.colorScheme, .dark)
                    if spec.themeID == state.themeID {
                        Button { Haptics.tap(); showLive = true } label: { Label("Make it live", systemImage: "livephoto") }
                            .buttonStyle(SecondaryButtonStyle(theme: t.forcedDark))
                            .environment(\.colorScheme, .dark)
                    }
                }
                .padding(16)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
            }
            if let toast = state.toast {
                VStack { ToastView(theme: t, text: toast).padding(.top, 70); Spacer() }
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: lockMode) { Haptics.select() }
        .onChange(of: depthGuide) { Haptics.tap() }
        .fullScreenCover(isPresented: $showLive) { LiveDetail(scene: t.liveScene).environmentObject(state) }
        .task { StockArt.prefetchFull(ThemeLibrary.theme(id: spec.themeID, custom: AppState.shared.customThemes)); rendered = WallpaperMaker.image(spec) }
    }
}

/// Marks where iOS puts the Lock Screen clock (same layout as LockScreenMock), so a subject can be framed for the Depth Effect.
struct DepthGuide: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let top = h * 0.08 + w * 0.06   // under the date line
            let clockH = w * 0.31
            let line = top + clockH * 0.5
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(.white.opacity(0.9), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    .frame(width: w * 0.86, height: clockH)
                    .offset(x: w * 0.07, y: top)
                // Lower half of the clock: where the subject's top should sit for iOS to lift it over the time.
                UnevenRoundedRectangle(bottomLeadingRadius: 18, bottomTrailingRadius: 18, style: .continuous)
                    .fill(Color.yellow.opacity(0.16))
                    .overlay(alignment: .top) { Rectangle().fill(Color.yellow.opacity(0.8)).frame(height: 1.5) }
                    .frame(width: w * 0.86, height: clockH * 0.5)
                    .offset(x: w * 0.07, y: line)
                Text("Subject's top goes in the yellow band")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Color.yellow))
                    .offset(x: w * 0.07, y: top + clockH + 8)
            }
            .frame(width: w, height: h, alignment: .topLeading)
        }
        .allowsHitTesting(false)
    }
}
