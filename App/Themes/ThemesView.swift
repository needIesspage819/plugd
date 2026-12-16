import SwiftUI

struct ThemesView: View {
    @EnvironmentObject var app: AppState
    @State private var filter = "All"
    @State private var search = ""
    @State private var detail: PlugdTheme?
    @State private var showMaker = false

    private var list: [PlugdTheme] {
        var l = app.allThemes
        switch filter {
        case "All": break
        case "Mine": l = app.customThemes
        case "Saved": l = l.filter { app.favorites.contains($0.id) }
        default: l = l.filter { $0.tags.contains(filter) }
        }
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty { l = l.filter { $0.name.lowercased().contains(q) || $0.vibe.lowercased().contains(q) } }
        return l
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
                        searchBar(t)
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
            .onAppear {
                if Snapshot.screen == "theme-detail" || Snapshot.screen == "apply-all" { detail = ThemeLibrary.theme(id: Snapshot.themeID ?? "sunsetDrive") }
                if Snapshot.screen == "theme-create" { showMaker = true }
            }
        }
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
            t.c0.ignoresSafeArea()
            ThemeArt(theme: t).opacity(0.35).blur(radius: 60).ignoresSafeArea()
            ScrollView {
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

                    HStack(spacing: 10) {
                        spec("Icons", t.iconStyle.label, "app.fill")
                        spec("Wallpaper", t.wallStyle.label, "photo.fill")
                        spec("Live", t.liveScene.label, t.liveScene.symbol)
                    }

                    VStack(spacing: 10) {
                        Button {
                            Haptics.tap(.medium); applyAll = true
                        } label: {
                            Label("Put on my phone", systemImage: "wand.and.stars")
                        }
                        .buttonStyle(PrimaryButtonStyle(theme: t.forcedDark))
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
                            Button {
                                app.apply(t, withChargeStyle: false); app.tab = .icons; dismiss()
                            } label: { Label("Icons", systemImage: "square.grid.2x2") }
                                .buttonStyle(SecondaryButtonStyle(theme: t.forcedDark))
                        }
                    }
                    Spacer(minLength: 30)
                }
                .padding(20)
            }
        }
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $applyAll) { ApplyAllSheet(theme: theme).environmentObject(app) }
        .onAppear { if Snapshot.screen == "apply-all" { applyAll = true } }
    }

    private func spec(_ title: String, _ value: String, _ symbol: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.accent)
            Text(value).font(.footnote.weight(.semibold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
            Text(title).font(.caption2).foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.07)))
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
                        picker(IconStyle.allCases, selected: draft.iconStyle, label: \.label) { draft.iconStyle = $0 }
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
