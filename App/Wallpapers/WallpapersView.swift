import SwiftUI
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

    static func save(_ spec: WallSpec) -> Bool {
        guard let img = image(spec) else { return false }
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
        return true
    }

    // The wallpapers Shortcuts uses for normal and charging.
    static func stored(_ key: String) -> WallSpec? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WallSpec.self, from: data)
    }
    static func store(_ spec: WallSpec, key: String) {
        if let data = try? JSONEncoder().encode(spec) { UserDefaults.standard.set(data, forKey: key) }
    }
    static let normalKey = "plugd.wall.normal"
    static let chargingKey = "plugd.wall.charging"
}

struct WallpapersView: View {
    @EnvironmentObject var state: AppState
    @State private var style: WallStyle? = nil
    @State private var open: WallSpec?
    @State private var showAllThemes = false
    @State private var showGuide = false
    @State private var openLive: LiveScene?
    @State private var showStudio = false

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
                        studioCard
                        LiveRow(open: $openLive)
                        chargingSwitchCard
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(specs) { spec in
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

    private var chargingSwitchCard: some View {
        let normal = WallpaperMaker.stored(WallpaperMaker.normalKey)
        let charging = WallpaperMaker.stored(WallpaperMaker.chargingKey)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconBadge(theme: theme, symbol: "bolt.badge.clock.fill")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Wallpaper switch when charging")
                        .font(.system(size: 16, weight: .semibold, design: theme.fontDesign))
                        .foregroundStyle(theme.ink)
                    Text("Pick one for normal and one for charging.")
                        .font(.system(size: 13, design: theme.fontDesign))
                        .foregroundStyle(theme.inkSoft)
                }
            }
            HStack(spacing: 12) {
                miniSlot("Normal", normal)
                Image(systemName: "arrow.right").foregroundStyle(theme.inkSoft)
                miniSlot("Charging", charging)
                Spacer()
                Button("Set up") { showGuide = true }
                    .font(.system(size: 14, weight: .semibold))
                    .buttonStyle(.bordered)
            }
        }
        .card(theme)
    }

    private func miniSlot(_ title: String, _ spec: WallSpec?) -> some View {
        HStack(spacing: 8) {
            Group {
                if let spec {
                    ThemeArt(theme: ThemeLibrary.theme(id: spec.themeID, custom: state.customThemes), style: spec.style, variant: spec.variant)
                } else {
                    theme.ink.opacity(0.1).overlay(Image(systemName: "plus").font(.caption).foregroundStyle(theme.inkSoft))
                }
            }
            .frame(width: 26, height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            Text(title).font(.system(size: 13, weight: .medium, design: theme.fontDesign)).foregroundStyle(theme.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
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
    @State private var lockMode = true
    @State private var rendered: UIImage?

    var body: some View {
        let t = ThemeLibrary.theme(id: spec.themeID, custom: state.customThemes)
        ZStack {
            ThemeArt(theme: t, style: spec.style, variant: spec.variant).ignoresSafeArea()
            if lockMode {
                LockScreenMock(theme: t)
            } else {
                HomeScreenMock(theme: t, showWallpaper: false)
            }
            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).frame(width: 40, height: 40)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    if let img = rendered {
                        ShareLink(item: Image(uiImage: img), preview: SharePreview("Plugd wallpaper", image: Image(uiImage: img))) {
                            Image(systemName: "square.and.arrow.up").font(.system(size: 16, weight: .bold)).frame(width: 40, height: 40)
                                .background(.ultraThinMaterial, in: Circle())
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
                }
                .padding(.horizontal, 20)
                Spacer()
                VStack(spacing: 10) {
                    Button {
                        if WallpaperMaker.save(spec) { Haptics.success(); state.flash("Saved to Photos") }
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
        .task { StockArt.prefetchFull(ThemeLibrary.theme(id: spec.themeID, custom: AppState.shared.customThemes)); rendered = WallpaperMaker.image(spec) }
    }
}
