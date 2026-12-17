import SwiftUI

struct ThemesView: View {
    @EnvironmentObject var app: AppState
    @State private var filter = "All"
    @State private var search = ""
    @State private var detail: PlugdTheme?
    @State private var showMaker = false
    @State private var showPhotoMaker = false
    @State private var showMixer = Snapshot.screen == "theme-mixer"
    @State private var sort: ThemeSort = .hot

    private var list: [PlugdTheme] {
        var l = app.allThemes
        switch filter {
        case "All": break
        case "Mine": l = app.customThemes
        case "Saved": l = l.filter { app.favorites.contains($0.id) }
        default: l = l.filter { $0.tags.contains(filter) }
        }
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty { l = l.filter { $0.name.lowercased().contains(q) || $0.vibe.lowercased().contains(q) || $0.tags.contains { $0.lowercased().hasPrefix(q) } } }
        return ThemeSort.order(l, by: sort)
    }

    var body: some View {
        let t = app.theme
        NavigationStack {
            ZStack {
                ScreenBackground(theme: t)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .top) {
                            ScreenTitle(theme: t, title: "Themes", subtitle: "\(app.allThemes.count) looks. Tap one to try it.")
                            Spacer()
                            Button { Haptics.tap(); showMaker = true } label: {
                                Image(systemName: "plus").font(.system(size: 18, weight: .bold))
                                    .frame(width: 44, height: 44)
                                    .background(Circle().fill(t.accent))
                                    .foregroundStyle(t.onAccent)
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityLabel("Make a theme")
                        }
                        sortBar(t)
                        searchBar(t)
                        if filter == "All" || filter == "Mine" {
                            PhotoThemeBanner(theme: t) { showPhotoMaker = true }
                            MixerBanner(theme: t) { showMixer = true }
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(["All", "Saved", "Mine"] + ThemeLibrary.filters.dropFirst(), id: \.self) { f in
                                    Chip(theme: t, label: f, symbol: f == "Saved" ? "heart.fill" : nil, selected: filter == f) {
                                        Haptics.select(); withAnimation(.snappy) { filter = f }
                                    }
                                }
                            }
                        }
                        if list.isEmpty {
                            emptyState(t)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                                ForEach(list) { th in
                                    Button { Haptics.tap(); detail = th } label: {
                                        ThemeCard(theme: th, current: th.id == app.themeID, favorite: app.favorites.contains(th.id), ui: t)
                                    }
                                    .buttonStyle(PressStyle())
                                    .contextMenu {
                                        Button("Apply", systemImage: "checkmark.circle") { app.apply(th) }
                                        Button(app.favorites.contains(th.id) ? "Unsave" : "Save", systemImage: "heart") { app.toggleFavorite(th.id) }
                                        if th.isCustom {
                                            Button("Delete", systemImage: "trash", role: .destructive) { app.deleteCustomTheme(th.id) }
                                        }
                                    }
                                }
                            }
                        }
                        Spacer(minLength: 90)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
                .scrollDismissesKeyboard(.immediately)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $detail) { th in ThemeDetailView(theme: th).environmentObject(app) }
            .sheet(isPresented: $showMaker) { ThemeMakerSheet(start: t).environmentObject(app) }
            .sheet(isPresented: $showPhotoMaker) { PhotoThemeMaker().environmentObject(app) }
            .sheet(isPresented: $showMixer) { ThemeMixerSheet(start: t).environmentObject(app) }
            .onAppear {
                if Snapshot.screen == "photo-maker" { showPhotoMaker = true }
                if Snapshot.screen == "photo-detail" { detail = app.customThemes.first { $0.id == "photo-demo" } }
                if Snapshot.screen == "theme-sections" { detail = ThemeLibrary.theme(id: Snapshot.themeID ?? "northPole") }
                if Snapshot.screen == "theme-detail" || Snapshot.screen == "apply-all" { detail = ThemeLibrary.theme(id: Snapshot.themeID ?? "sunsetDrive") }
                if Snapshot.screen == "theme-create" { showMaker = true }
            }
        }
    }

    private func sortBar(_ t: PlugdTheme) -> some View {
        HStack(spacing: 4) {
            ForEach(ThemeSort.allCases) { s in
                Button {
                    Haptics.select(); withAnimation(.snappy) { sort = s }
                } label: {
                    Label(s.rawValue, systemImage: s.symbol)
                        .font(.system(size: 14, weight: .semibold, design: t.fontDesign))
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background(Capsule().fill(sort == s ? t.accent : .clear))
                        .foregroundStyle(sort == s ? t.onAccent : t.ink.opacity(0.75))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Capsule().fill(t.ink.opacity(0.07)))
    }

    private func searchBar(_ t: PlugdTheme) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(t.inkSoft)
            TextField("Search themes", text: $search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(t.ink)
            if !search.isEmpty {
                Button { search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(t.inkSoft) }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(t.ink.opacity(0.07)))
    }

    private func emptyState(_ t: PlugdTheme) -> some View {
        VStack(spacing: 10) {
            Image(systemName: filter == "Mine" ? "paintpalette" : "heart").font(.system(size: 34)).foregroundStyle(t.accent)
            Text(filter == "Mine" ? "No themes of yours yet" : filter == "Saved" ? "Nothing saved yet" : "No match")
                .font(.headline).foregroundStyle(t.ink)
            Text(filter == "Mine" ? "Tap + to make one in a minute." : "Hold a theme and tap Save.")
                .font(.subheadline).foregroundStyle(t.inkSoft)
            if filter == "Mine" {
                Button("Make a theme") { showMaker = true }.buttonStyle(PrimaryButtonStyle(theme: t, wide: false))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

/// Grid card: a mini phone with the theme on it.
struct ThemeCard: View {
    let theme: PlugdTheme
    let current: Bool
    let favorite: Bool
    let ui: PlugdTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topTrailing) {
                HomeScreenMock(theme: theme, showLabels: false)
                    .aspectRatio(9 / 19.5, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(current ? ui.accent : Color.white.opacity(0.12), lineWidth: current ? 3 : 1))
                HStack(spacing: 6) {
                    if favorite { badge("heart.fill") }
                    if current { badge("checkmark") }
                }
                .padding(8)
                HStack(spacing: 4) {
                    Image(systemName: theme.hasPhotos ? "photo.fill" : "livephoto")
                    Text(theme.hasPhotos ? "PHOTO" : "LIVE")
                }
                .font(.system(size: 9, weight: .heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 7).padding(.vertical, 4)
                .background(Capsule().fill(.black.opacity(0.45)))
                .padding(8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(theme.name).font(.system(.subheadline, design: theme.fontDesign, weight: .semibold)).foregroundStyle(ui.ink).lineLimit(1)
                    Spacer(minLength: 0)
                    Swatches(theme: theme, size: 10)
                }
                Text(theme.vibe).font(.caption).foregroundStyle(ui.inkSoft).lineLimit(1)
            }
            .padding(.horizontal, 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(theme.name). \(theme.vibe)\(current ? ". In use" : "")")
    }

    private func badge(_ s: String) -> some View {
        Image(systemName: s).font(.system(size: 11, weight: .heavy))
            .foregroundStyle(ui.onAccent)
            .frame(width: 24, height: 24)
            .background(Circle().fill(ui.accent))
    }
}

// MARK: - Detail

struct ThemeDetailView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    let theme: PlugdTheme
    @State private var page = 0
    @State private var applyAll = false

    var body: some View {
        let t = theme
        ZStack {
            (t.isDark ? t.c0 : t.c0.mix(with: .black, by: 0.82)).ignoresSafeArea()
            ThemeArt(theme: t).opacity(t.isDark ? 0.35 : 0.22).blur(radius: 60).ignoresSafeArea()
            ScrollViewReader { proxy in
            ScrollView(.vertical) {
                VStack(spacing: 20) {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 15, weight: .bold))
                                .frame(width: 38, height: 38).background(Circle().fill(.ultraThinMaterial))
                        }
                        Spacer()
                        if let link = t.shareURL {
                            ShareLink(item: link, subject: Text("\(t.name) for Plugd"), message: Text("Open this on your iPhone to get my \(t.name) theme in Plugd.")) {
                                Image(systemName: "square.and.arrow.up").font(.system(size: 15, weight: .bold))
                                    .frame(width: 38, height: 38).background(Circle().fill(.ultraThinMaterial))
                            }
                            .accessibilityLabel("Share theme")
                        }
                        Button { Haptics.tap(); app.toggleFavorite(t.id) } label: {
                            Image(systemName: app.favorites.contains(t.id) ? "heart.fill" : "heart").font(.system(size: 16, weight: .bold))
                                .frame(width: 38, height: 38).background(Circle().fill(.ultraThinMaterial))
                        }
                        .accessibilityLabel("Save theme")
                    }
                    .foregroundStyle(.white)

                    TabView(selection: $page) {
                        PhoneFrame { HomeScreenMock(theme: t) }.padding(.horizontal, 60).tag(0)
                        PhoneFrame { ZStack { ThemeArt(theme: t, variant: 1); LockScreenMock(theme: t) } }.padding(.horizontal, 60).tag(1)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .always))
                    .frame(height: 470)

                    VStack(spacing: 6) {
                        Text(t.name).font(.system(size: 32, weight: .bold, design: t.fontDesign)).foregroundStyle(.white)
                        Text(t.vibe).font(.subheadline).foregroundStyle(.white.opacity(0.7))
                        if let c = t.credit { Text(c).font(.caption2).foregroundStyle(.white.opacity(0.45)) }
                    }

                    Text("\(AppCatalog.all.count) icons · \(Cutouts.image(t, 1) != nil ? 20 : 4) widgets · \(t.hasPhotos ? "\(t.wallPhotos.count + 2) wallpapers" : "live wallpaper")")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.6))

                    Color.clear.frame(height: 1).id("sections")
                    section("Icons", action: "See all") { app.apply(t, withChargeStyle: false); app.tab = .icons; dismiss() } content: {
                        VStack(alignment: .leading, spacing: 10) {
                            iconRow(t, style: nil)
                            if IconPack.hasPhotos(t), IconPack.image(AppCatalog.all[0], t) != nil {
                                Text(t.iconStyle == .photo ? "Or the crafted set" : "Or photo icons").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.6))
                                iconRow(t, style: t.iconStyle == .photo ? .theme : .photo)
                            }
                        }
                    }
                    section("Widgets", action: nil, run: {}) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                if Cutouts.image(t, 1) != nil {
                                    StickerFace(theme: t).frame(width: 130, height: 130)
                                    if Cutouts.image(t, 3) != nil { StickerFace(theme: t, variant: 3).frame(width: 130, height: 130) }
                                    if Cutouts.image(t, 4) != nil || Cutouts.image(t, 3) != nil {
                                        ShelfFace(theme: t).frame(width: 276, height: 130)
                                            .background(t.wallPhoto(0).map { Image(uiImage: $0).resizable().scaledToFill().blur(radius: 6) }.map { AnyView($0) } ?? AnyView(t.c0))
                                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                    }
                                    if let tile = Cutouts.image(t, 2) {
                                        Image(uiImage: tile).resizable().scaledToFill().frame(width: 276, height: 130)
                                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                    }
                                    // Desk accessories: tear-off calendar, alarm clock and cork board, standing on the theme's wallpaper.
                                    Group {
                                        DatePadFace(theme: t, date: .now).padding(-14).frame(width: 130, height: 130)
                                        AlarmClockFace(theme: t, date: .now).padding(-14).frame(width: 130, height: 130)
                                        if Cutouts.image(t, 7) != nil { CorkBoardFace(theme: t).padding(-14).frame(width: 276, height: 290) }
                                        if Cutouts.image(t, 8) != nil { GarlandFace(theme: t).frame(width: 276, height: 130) }
                                        if Cutouts.image(t, 9) != nil { RecordPlayerFace(theme: t).frame(width: 276, height: 130) }
                                        if Cutouts.image(t, 10) != nil { PowerJarFace(theme: t, level: 0.64, charging: true).frame(width: 130, height: 130) }
                                        if Cutouts.image(t, 12) != nil { InstantCameraFace(theme: t).frame(width: 130, height: 130) }
                                        if Cutouts.image(t, 13) != nil { StickyNoteFace(theme: t).frame(width: 130, height: 130) }
                                        if Cutouts.image(t, 14) != nil { RetroTVFace(theme: t).frame(width: 130, height: 130) }
                                        Group {
                                            if Cutouts.image(t, 17) != nil { WeatherWindowFace(theme: t, temp: 34, sky: .snow).frame(width: 130, height: 130) }
                                            if Cutouts.image(t, 20) != nil { ChecklistFace<AnyView>(theme: t).frame(width: 130, height: 130) }
                                            if Cutouts.image(t, 21) != nil { SnowGlobeFace(theme: t).frame(width: 130, height: 130) }
                                        }
                                    }
                                    .background(t.wallPhoto(0).map { Image(uiImage: $0).resizable().scaledToFill().blur(radius: 6) }.map { AnyView($0) } ?? AnyView(t.c0))
                                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                }
                                ThemeWidgetView(theme: t, kind: .art).frame(width: 130, height: 130)
                                ThemeWidgetView(theme: t, kind: .wide).frame(width: 276, height: 130)
                                ThemeWidgetView(theme: t, kind: .battery).frame(width: 130, height: 130)
                                ThemeWidgetView(theme: t, kind: .date).frame(width: 130, height: 130)
                            }
                        }
                    }
                    section("Wallpapers", action: nil, run: {}) {
                        HStack(spacing: 12) {
                            wallThumb("Home") { ThemeArt(theme: t) }
                            wallThumb("Lock") { ThemeArt(theme: t, variant: Cutouts.image(t, 1) != nil ? ThemeArt.objectDepthPreview : 1) }
                            wallThumb("Live: \(t.liveScene.label)") { LiveSceneView(scene: t.liveScene, theme: t, fps: 20, object: Cutouts.image(t, 1) != nil) }
                            if t.wallPhotos.count > 1 {
                                Button {
                                    let ok = WallpaperMaker.save(WallSpec(themeID: t.id, style: t.wallStyle, variant: 1))
                                    Haptics.success(); app.flash(ok ? "Scrapbook saved to Photos" : "Couldn't save")
                                } label: { wallThumb("Scrapbook") { ThemeArt(theme: t, variant: 1) } }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            Haptics.success(); app.apply(t); dismiss()
                        } label: { Label(app.themeID == t.id ? "In use" : "Use in app", systemImage: "checkmark.circle") }
                            .buttonStyle(SecondaryButtonStyle(theme: t.forcedDark))
                        Button {
                            let ok = WallpaperMaker.save(WallSpec(themeID: t.id, style: t.wallStyle, variant: 0))
                            app.flash(ok ? "Wallpaper saved to Photos" : "Couldn't save")
                        } label: { Label("Wallpaper", systemImage: "square.and.arrow.down") }
                            .buttonStyle(SecondaryButtonStyle(theme: t.forcedDark))
                    }
                    Spacer(minLength: 90)
                }
                .padding(20)
            }
            .onAppear {
                if Snapshot.screen == "theme-sections" || Snapshot.screen == "photo-detail" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { proxy.scrollTo("sections", anchor: .top) }
                }
            }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                Haptics.tap(.medium); applyAll = true
            } label: {
                Label("Put on my phone", systemImage: "wand.and.stars")
            }
            .buttonStyle(PrimaryButtonStyle(theme: theme.forcedDark))
            .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 6)
            .background(LinearGradient(colors: [.clear, theme.c0.opacity(0.95)], startPoint: .top, endPoint: .center).ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $applyAll) { ApplyAllSheet(theme: theme).environmentObject(app) }
        .onAppear { if Snapshot.screen == "apply-all" { applyAll = true } }
    }

    private func section<C: View>(_ title: String, action: String?, run: @escaping () -> Void, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(.system(size: 20, weight: .bold, design: theme.fontDesign)).foregroundStyle(.white)
                Spacer()
                if let action {
                    Button(action) { Haptics.tap(); run() }.font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
                }
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func iconRow(_ t: PlugdTheme, style: IconStyle?) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(PreviewApps.list.prefix(16)) { a in
                    VStack(spacing: 5) {
                        ThemedIcon(app: a, theme: t, style: style, size: 56)
                        Text(a.name).font(.system(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.75)).lineLimit(1).frame(width: 62)
                    }
                }
            }
        }
    }

    private func wallThumb<C: View>(_ label: String, @ViewBuilder _ art: () -> C) -> some View {
        VStack(spacing: 6) {
            art()
                .aspectRatio(9 / 19.5, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.15), lineWidth: 1))
            Text(label).font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Maker

struct ThemeMakerSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PlugdTheme
    @State private var c: [Color]
    @State private var accent: Color

    init(start: PlugdTheme) {
        var d = start
        d.id = "custom-" + UUID().uuidString.prefix(8).lowercased()
        d.name = "My Theme"
        d.vibe = "Made by me"
        d.isCustom = true
        d.tags = ["Mine"]
        _draft = State(initialValue: d)
        _c = State(initialValue: start.colors)
        _accent = State(initialValue: start.accent)
    }

    private var built: PlugdTheme {
        var t = draft
        t.palette = c.map { $0.hexString }
        t.accentHex = accent.hexString
        t.glyphHex = accent.hexString
        t.isDark = c[0].luminance < 0.5
        if t.name.trimmingCharacters(in: .whitespaces).isEmpty { t.name = "My Theme" }
        return t
    }

    var body: some View {
        let t = built
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    PhoneFrame(corner: 28) { HomeScreenMock(theme: t, showLabels: false) }
                        .frame(width: 170, height: 368)
                        .animation(.smooth, value: t)

                    TextField("Name", text: $draft.name)
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.06)))

                    group("Colors") {
                        HStack(spacing: 12) {
                            ForEach(0..<4, id: \.self) { i in
                                ColorPicker("", selection: $c[i], supportsOpacity: false).labelsHidden()
                            }
                            Divider().frame(height: 28)
                            ColorPicker("", selection: $accent, supportsOpacity: false).labelsHidden()
                            Spacer()
                            Button { Haptics.tap(); shuffle() } label: { Label("Shuffle", systemImage: "dice.fill") }
                                .buttonStyle(.bordered)
                        }
                        Text("Base, mid, glow, pop, then accent.").font(.caption).foregroundStyle(.secondary)
                    }

                    group("Icon style") {
                        picker(IconStyle.allCases.filter { $0 != .photo && $0 != .real3D && $0 != .theme }, selected: draft.iconStyle, label: \.label) { draft.iconStyle = $0 }
                    }
                    group("Wallpaper") {
                        picker(WallStyle.allCases, selected: draft.wallStyle, label: \.label) { draft.wallStyle = $0 }
                    }
                    group("Charging") {
                        picker(ChargeStyle.allCases, selected: draft.chargeStyle, label: \.label) { draft.chargeStyle = $0 }
                    }
                    group("Font") {
                        picker(ThemeFont.allCases, selected: draft.font, label: \.rawValue.capitalized) { draft.font = $0 }
                    }
                }
                .padding(20)
            }
            .navigationTitle("New theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Haptics.success()
                        app.saveCustomTheme(t)
                        app.apply(t)
                        dismiss()
                    }.fontWeight(.bold)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func group<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased()).font(.caption.weight(.bold)).foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func picker<T: Hashable>(_ all: [T], selected: T, label: KeyPath<T, String>, set: @escaping (T) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(all, id: \.self) { v in
                    Button { Haptics.select(); set(v) } label: {
                        Text(v[keyPath: label]).font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Capsule().fill(v == selected ? Color.accentColor : Color.primary.opacity(0.07)))
                            .foregroundStyle(v == selected ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Random harmonious palette from one hue.
    private func shuffle() {
        let h = Double.random(in: 0...1)
        let base = Color(hue: h, saturation: 0.55, brightness: 0.08)
        let mid = Color(hue: h, saturation: 0.6, brightness: 0.28)
        let glow = Color(hue: (h + 0.08).truncatingRemainder(dividingBy: 1), saturation: 0.75, brightness: 0.95)
        let pop = Color(hue: (h + 0.45).truncatingRemainder(dividingBy: 1), saturation: 0.7, brightness: 1)
        withAnimation(.smooth) {
            c = [base, mid, glow, pop]
            accent = pop
        }
    }
}


/// Hot, New and Popular orders for the theme grid.
enum ThemeSort: String, CaseIterable, Identifiable {
    case hot = "Hot", new = "New", popular = "Popular"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .hot: return "flame.fill"
        case .new: return "sparkles"
        case .popular: return "star.fill"
        }
    }

    static let popularIDs = ["northPole", "heroSplash", "neonVolt", "blockBuilder", "brainrot", "midnightGlass", "sunsetDrive",
                             "dracula", "pixelQuest", "tokyoNeon", "catppuccin", "auraFarm", "cherryBlossom", "monoNoir",
                             "synthwave84", "stickerBomb", "villainHour", "blockNight", "twinkle", "candyPop"]
    private static let newIDs = (ThemeLibrary.art + ThemeLibrary.seasonal + ThemeLibrary.openSource).map(\.id)

    /// Tag that is in season this month.
    static var seasonTag: String? {
        switch Calendar.current.component(.month, from: .now) {
        case 11, 12: return "Christmas"
        default: return "Seasonal"
        }
    }

    static func order(_ list: [PlugdTheme], by sort: ThemeSort) -> [PlugdTheme] {
        func pop(_ t: PlugdTheme) -> Int { popularIDs.firstIndex(of: t.id) ?? 500 }
        func fresh(_ t: PlugdTheme) -> Int { t.isCustom ? -1 : (newIDs.firstIndex(of: t.id) ?? 1000) }
        let indexed = Array(list.enumerated())
        let out: [(offset: Int, element: PlugdTheme)]
        switch sort {
        case .hot:
            let tag = seasonTag
            out = indexed.sorted { a, b in
                let sa = a.element.tags.contains(tag ?? "") ? 0 : 1, sb = b.element.tags.contains(tag ?? "") ? 0 : 1
                if sa != sb { return sa < sb }
                let pa = pop(a.element), pb = pop(b.element)
                return pa != pb ? pa < pb : a.offset < b.offset
            }
        case .new:
            out = indexed.sorted { a, b in
                let fa = fresh(a.element), fb = fresh(b.element)
                return fa != fb ? fa < fb : a.offset < b.offset
            }
        case .popular:
            out = indexed.sorted { a, b in
                let pa = pop(a.element), pb = pop(b.element)
                return pa != pb ? pa < pb : a.offset < b.offset
            }
        }
        return out.map(\.element)
    }
}
