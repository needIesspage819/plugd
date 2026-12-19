import SwiftUI

struct ThemesView: View {
    @EnvironmentObject var app: AppState
    @State private var filter = "All"
    @State private var search = ""
    @FocusState private var searchFocused: Bool
    @State private var detail: PlugdTheme?
    /// Themes the open detail can swipe through, in the order they were shown.
    @State private var detailQueue: [PlugdTheme] = []
    @State private var showMaker = false
    @State private var showPhotoMaker = false
    @State private var showMixer = Snapshot.screen == "theme-mixer"
    @State private var sort: ThemeSort = .hot
    /// Card the open theme zooms out of.
    @State private var zoomID = ""
    /// Featured poster page on screen.
    @State private var featuredPage: String?
    @Namespace private var zoom
    /// Last "Surprise me" picks (JSON string array), so the dice doesn't repeat itself.
    @AppStorage("plugd.themes.surprised") private var surprisedJSON = "[]"

    private var searchQuery: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var showsBrowseLayout: Bool { filter == "All" && searchQuery.isEmpty && !searchFocused }
    private var isPresentingSheet: Bool { detail != nil || showMaker || showPhotoMaker || showMixer }

    private var list: [PlugdTheme] {
        var l = app.allThemes
        switch filter {
        case "All": break
        case "Mine": l = app.customThemes
        case "Favourites": l = favouriteThemes
        default:
            if let m = ThemeMood.named(filter) { l = l.filter { m.matches($0) } } else { l = l.filter { $0.tags.contains(filter) } }
        }
        let q = searchQuery
        if !q.isEmpty { l = l.filter { ThemeSearch.matches($0, query: q) } }
        // Favourites keep the order you hearted them in, newest first.
        return filter == "Favourites" && q.isEmpty ? l : ThemeSort.order(l, by: sort)
    }

    private var favouriteThemes: [PlugdTheme] {
        app.favorites.reversed().compactMap { id in app.allThemes.first { $0.id == id } }
    }

    /// The theme in use, then the ones used before it.
    private var recentThemes: [PlugdTheme] {
        var ids: [String] = [app.themeID]
        for id in app.recent where !ids.contains(id) { ids.append(id) }
        return ids.compactMap { id in app.allThemes.first { $0.id == id } }
    }

    private var chips: [String] {
        var out = ["All", "Favourites", "Mine"]
        for f in ThemeMood.all.map(\.name) + ThemeLibrary.filters.dropFirst() where !out.contains(f) { out.append(f) }
        return out
    }

    private var surprised: [String] {
        get { (try? JSONDecoder().decode([String].self, from: Data(surprisedJSON.utf8))) ?? [] }
        nonmutating set { surprisedJSON = (try? JSONEncoder().encode(newValue)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]" }
    }

    var body: some View {
        let t = app.theme
        NavigationStack {
            GeometryReader { geo in
            ZStack {
                ScreenBackground(theme: t)
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        // Browsing opens on a full-bleed poster like the onboarding; searching or filtering drops it.
                        if showsBrowseLayout {
                            featuredPoster(t, top: geo.safeAreaInsets.top)
                                .padding(.horizontal, -20)
                        } else {
                            header(t, onArt: false)
                                .padding(.top, geo.safeAreaInsets.top + 8)
                        }
                        searchBar(t)
                        if showsBrowseLayout {
                            HStack(spacing: 12) {
                                makeTile(t, "Theme from anything", symbol: "wand.and.stars", art: ThemeLibrary.theme(id: "northPole")) { showPhotoMaker = true }
                                makeTile(t, "Mix themes", symbol: "square.stack.3d.up.fill", art: ThemeLibrary.theme(id: "tokyoNeon")) { showMixer = true }
                            }
                            if recentThemes.count > 1 {
                                shelf(t, "Recently used", symbol: "clock.arrow.circlepath", items: recentThemes, key: "recent")
                            }
                            if !favouriteThemes.isEmpty {
                                shelf(t, "Favourites", symbol: "heart.fill", items: favouriteThemes, key: "fav") {
                                    withAnimation(.snappy) { filter = "Favourites" }
                                }
                            }
                            moodsRow(t)
                        }
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text(filter == "All" ? "All themes" : filter)
                                    .font(.system(size: 24, weight: .bold, design: t.fontDesign)).foregroundStyle(t.ink)
                                Spacer()
                                sortMenu(t)
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(chips, id: \.self) { f in
                                        Chip(theme: t, label: f, symbol: f == "Favourites" ? "heart.fill" : nil, selected: filter == f) {
                                            withAnimation(.snappy) { filter = f }
                                        }
                                    }
                                }
                            }
                            .scrollClipDisabled()
                        }
                        if list.isEmpty {
                            emptyState(t)
                        } else {
                            let shown = list
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 24) {
                                ForEach(shown) { th in
                                    Button { open(th, from: shown, zoom: th.id) } label: {
                                        ThemeCard(theme: th, current: th.id == app.themeID, favorite: false, ui: t)
                                    }
                                    .buttonStyle(PressStyle())
                                    .overlay(alignment: .topLeading) { heartButton(t, th) }
                                    .matchedTransitionSource(id: th.id, in: zoom)
                                    .contextMenu {
                                        Button("Apply", systemImage: "checkmark.circle") { app.apply(th) }
                                        Button(app.favorites.contains(th.id) ? "Remove from favourites" : "Add to favourites", systemImage: "heart") { app.toggleFavorite(th.id) }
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
                }
                .scrollDismissesKeyboard(.immediately)
                .ignoresSafeArea(edges: .top)
            }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $detail) { th in
                ThemeDetailView(theme: th, queue: detailQueue).environmentObject(app)
                    .navigationTransition(.zoom(sourceID: zoomID, in: zoom))
            }
            .sheet(isPresented: $showMaker) { ThemeMakerSheet(start: t).environmentObject(app) }
            .sheet(isPresented: $showPhotoMaker) { PhotoThemeMaker().environmentObject(app) }
            .sheet(isPresented: $showMixer) { ThemeMixerSheet(start: t).environmentObject(app) }
            .onChange(of: isPresentingSheet) { _, presented in
                if presented { searchFocused = false }
            }
            .onDisappear { searchFocused = false }
            .onAppear {
                if Snapshot.screen == "photo-maker" { showPhotoMaker = true }
                if Snapshot.screen == "theme-mixer" { showMixer = true }
                if Snapshot.screen == "photo-detail" { detail = app.customThemes.first { $0.id == "photo-demo" } }
                if Snapshot.screen == "theme-sections" { detail = ThemeLibrary.theme(id: Snapshot.themeID ?? "northPole") }
                if Snapshot.screen == "theme-detail" || Snapshot.screen == "apply-all" { detail = ThemeLibrary.theme(id: Snapshot.themeID ?? "sunsetDrive") }
                if Snapshot.screen == "theme-create" { showMaker = true }
            }
        }
    }

    private func open(_ th: PlugdTheme, from queue: [PlugdTheme], zoom id: String) {
        Haptics.tap()
        detailQueue = queue
        zoomID = id
        detail = th
    }

    /// Random theme from what's on screen, skipping the one in use, recent ones and the last dozen dice rolls.
    private func surprise() {
        let base = filter == "All" && search.isEmpty ? app.allThemes : list
        let avoid = Set([app.themeID] + app.recent + surprised)
        var pool = base.filter { !avoid.contains($0.id) }
        if pool.isEmpty { pool = base.filter { $0.id != app.themeID } }
        guard let pick = pool.randomElement() else { Haptics.select(); return }
        surprised = Array(([pick.id] + surprised.filter { $0 != pick.id }).prefix(12))
        Haptics.success()
        detailQueue = base
        zoomID = pick.id
        detail = pick
    }

    private func heartButton(_ t: PlugdTheme, _ th: PlugdTheme) -> some View {
        let on = app.favorites.contains(th.id)
        return Button {
            Haptics.tap()
            withAnimation(.snappy) { app.toggleFavorite(th.id) }
        } label: {
            Image(systemName: on ? "heart.fill" : "heart")
                .font(.system(size: 12, weight: .heavy))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(on ? t.onAccent : Color.white)
                .frame(width: 30, height: 30)
                .background(Circle().fill(on ? AnyShapeStyle(t.accent) : AnyShapeStyle(Material.ultraThinMaterial)))
                .environment(\.colorScheme, .dark)
        }
        .buttonStyle(PressStyle())
        .padding(10)
        .accessibilityLabel(on ? "Remove \(th.name) from favourites" : "Add \(th.name) to favourites")
    }

    /// Small wallpaper row: recently used or favourites.
    private func shelf(_ t: PlugdTheme, _ title: String, symbol: String, items: [PlugdTheme], key: String, seeAll: (() -> Void)? = nil) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 15, weight: .bold)).foregroundStyle(t.accent)
                Text(title).font(.system(size: 22, weight: .bold, design: t.fontDesign)).foregroundStyle(t.ink)
                Spacer()
                if let seeAll {
                    Button("See all") { Haptics.tap(); seeAll() }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(t.accent)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(items) { th in
                        Button { open(th, from: items, zoom: key + "-" + th.id) } label: { shelfCard(t, th) }
                            .buttonStyle(PressStyle())
                            .matchedTransitionSource(id: key + "-" + th.id, in: zoom)
                    }
                }
            }
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .scrollClipDisabled()
            .padding(.horizontal, -20)
        }
    }

    private func shelfCard(_ t: PlugdTheme, _ th: PlugdTheme) -> some View {
        let current = th.id == app.themeID
        return VStack(spacing: 6) {
            ThemeArt(theme: th).frame(width: 104, height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(t.accent, lineWidth: current ? 3 : 0))
            Text(th.name).font(.system(size: 13, weight: .semibold, design: t.fontDesign))
                .foregroundStyle(t.ink).lineLimit(1).frame(width: 104)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(th.name)\(current ? ". In use" : "")")
    }

    /// Collections built from each theme's tags, words and colours.
    private func moodsRow(_ t: PlugdTheme) -> some View {
        let all = app.allThemes
        let moods = ThemeMood.all.filter { m in all.filter { m.matches($0) }.count >= 2 }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Moods").font(.system(size: 22, weight: .bold, design: t.fontDesign)).foregroundStyle(t.ink)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(moods) { m in
                        Button {
                            Haptics.tap()
                            withAnimation(.snappy) { filter = m.name }
                        } label: { moodTile(t, m, themes: all.filter { m.matches($0) }) }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .scrollClipDisabled()
            .padding(.horizontal, -20)
        }
    }

    private func moodTile(_ t: PlugdTheme, _ m: ThemeMood, themes: [PlugdTheme]) -> some View {
        let cover = ThemeSort.order(themes, by: .hot).first ?? t
        return ZStack(alignment: .bottomLeading) {
            ThemeArt(theme: cover, variant: 0)
            LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: m.symbol).font(.system(size: 15, weight: .bold))
                Text(m.name).font(.system(size: 17, weight: .bold, design: t.fontDesign)).lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(12)
        }
        .frame(width: 150, height: 104)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(m.name) mood, \(themes.count) themes")
    }


    /// One quiet pill instead of a three-way bar.
    private func sortMenu(_ t: PlugdTheme) -> some View {
        Menu {
            Picker("Sort", selection: $sort) {
                ForEach(ThemeSort.allCases) { s in
                    Label(s.rawValue, systemImage: s.symbol).tag(s)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: sort.symbol).font(.system(size: 12, weight: .bold))
                Text(sort.rawValue)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .heavy))
            }
            .font(.system(size: 14, weight: .semibold, design: t.fontDesign))
            .foregroundStyle(t.ink.opacity(0.85))
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Capsule().fill(t.ink.opacity(0.08)))
        }
        .onChange(of: sort) { _, _ in Haptics.select() }
    }

    private var featured: [PlugdTheme] { Array(ThemeSort.order(ThemeLibrary.gallery, by: .hot).prefix(6)) }

    /// Title, dice and + : white on the poster, theme ink on the plain page.
    private func header(_ t: PlugdTheme, onArt: Bool) -> some View {
        let ink: Color = onArt ? .white : t.ink
        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Themes").font(PosterType.title(t.fontDesign)).foregroundStyle(ink)
                Text("\(app.allThemes.count) looks").font(.system(size: 15, weight: .medium, design: t.fontDesign))
                    .foregroundStyle(ink.opacity(0.7))
            }
            .shadow(color: .black.opacity(onArt ? 0.35 : 0), radius: 10)
            Spacer()
            Button { surprise() } label: {
                if onArt {
                    GlassIcon(symbol: "dice.fill", size: 46)
                } else {
                    Image(systemName: "dice.fill").font(.system(size: 18, weight: .bold))
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(t.ink.opacity(0.1)))
                        .foregroundStyle(t.ink)
                }
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Surprise me")
            Button { Haptics.tap(); showMaker = true } label: {
                Image(systemName: "plus").font(.system(size: 18, weight: .bold))
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(t.accent))
                    .foregroundStyle(t.onAccent)
                    .shadow(color: t.accent.opacity(0.4), radius: 12, y: 4)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Make a theme")
        }
    }

    /// The hottest looks edge to edge under the status bar, one page at a time, with onboarding's dots.
    private func featuredPoster(_ t: PlugdTheme, top: CGFloat) -> some View {
        let items = featured
        let index: Int = items.firstIndex { $0.id == featuredPage } ?? 0
        let height: CGFloat = top + 580
        return ZStack(alignment: .top) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(items) { th in
                        Button { open(th, from: items, zoom: "featured-" + th.id) } label: {
                            FeaturedCard(theme: th, current: th.id == app.themeID, bleed: true, topInset: top)
                        }
                        .buttonStyle(.plain)
                        .containerRelativeFrame(.horizontal)
                        .matchedTransitionSource(id: "featured-" + th.id, in: zoom)
                        .id(th.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $featuredPage)
            .onChange(of: featuredPage) { _, _ in Haptics.select() }
            header(t, onArt: true)
                .padding(.horizontal, 20)
                .padding(.top, top + 8)
            PageDots(count: items.count, index: index)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 20)
        }
        .frame(height: height)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 36, bottomTrailingRadius: 36, style: .continuous))
    }

    private func makeTile(_ t: PlugdTheme, _ title: String, symbol: String, art: PlugdTheme, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            ZStack(alignment: .bottomLeading) {
                ThemeArt(theme: art, variant: 0)
                LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: symbol).font(.system(size: 17, weight: .bold))
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(.ultraThinMaterial))
                        .environment(\.colorScheme, .dark)
                    Text(title).font(.system(size: 16, weight: .bold, design: t.fontDesign))
                        .lineLimit(2).multilineTextAlignment(.leading)
                }
                .foregroundStyle(.white)
                .padding(14)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private func searchBar(_ t: PlugdTheme) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(t.inkSoft)
            TextField("Search names, moods, colours", text: $search)
                .focused($searchFocused)
                .onSubmit { searchFocused = false }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(t.ink)
            if !search.isEmpty {
                Button { search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(t.inkSoft) }
                    .accessibilityLabel("Clear theme search")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(t.ink.opacity(0.07)))
    }

    private func emptyState(_ t: PlugdTheme) -> some View {
        let searching = !searchQuery.isEmpty
        let emptyMine = !searching && filter == "Mine"
        let emptyFavourites = !searching && filter == "Favourites"
        let title: String
        let detail: String
        if searching {
            title = "No matching themes"
            detail = filter == "All" ? "Try another name, mood or colour." : "Nothing in \(filter) matches this search."
        } else if emptyMine {
            title = "No themes of yours yet"
            detail = "Make a theme to start your collection."
        } else if emptyFavourites {
            title = "No favourites yet"
            detail = "Tap the heart on any theme to save it here."
        } else {
            title = "No themes in this filter"
            detail = "Browse all themes to see the full collection."
        }

        return VStack(spacing: 10) {
            Image(systemName: emptyMine ? "paintpalette" : emptyFavourites ? "heart" : "magnifyingglass")
                .font(.system(size: 34)).foregroundStyle(t.accent)
                .accessibilityHidden(true)
            Text(title).font(.headline).foregroundStyle(t.ink)
            Text(detail).font(.subheadline).foregroundStyle(t.inkSoft)

            if searching {
                if filter != "All" {
                    Button("Search all themes") { filter = "All" }
                        .buttonStyle(PrimaryButtonStyle(theme: t, wide: false))
                }
                Button("Clear search") { search = "" }
                    .buttonStyle(SecondaryButtonStyle(theme: t, wide: false))
            } else if emptyMine {
                Button("Make a theme") { showMaker = true }
                    .buttonStyle(PrimaryButtonStyle(theme: t, wide: false))
            } else if filter != "All" {
                Button("Browse all themes") { filter = "All" }
                    .buttonStyle(SecondaryButtonStyle(theme: t, wide: false))
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

/// Grid card: the theme's home screen, big, with just its name under it.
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
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(current ? ui.accent : Color.white.opacity(0.1), lineWidth: current ? 3 : 1))
                    .shadow(color: .black.opacity(ui.isDark ? 0.35 : 0.15), radius: 14, y: 8)
                HStack(spacing: 6) {
                    if favorite { badge("heart.fill") }
                    if current { badge("checkmark") }
                }
                .padding(10)
            }
            Text(theme.name)
                .font(.system(size: 16, weight: .semibold, design: theme.fontDesign))
                .foregroundStyle(ui.ink).lineLimit(1)
                .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(theme.name). \(theme.vibe)\(current ? ". In use" : "")")
    }

    private func badge(_ s: String) -> some View {
        Image(systemName: s).font(.system(size: 11, weight: .heavy))
            .foregroundStyle(ui.onAccent)
            .frame(width: 26, height: 26)
            .background(Circle().fill(ui.accent))
    }
}

/// Featured poster: the theme's art edge to edge with its phone floating on it.
/// `bleed` drops the card edge and leaves room for a header above and page dots below.
struct FeaturedCard: View {
    let theme: PlugdTheme
    let current: Bool
    var bleed = false
    var topInset: CGFloat = 0

    var body: some View {
        let phoneTop: CGFloat = bleed ? topInset + 92 : 44
        let textBottom: CGFloat = bleed ? 54 : 20
        let corner: CGFloat = bleed ? 0 : 32
        ZStack(alignment: .bottomLeading) {
            ThemeArt(theme: theme)
            PhoneFrame(corner: 26) { HomeScreenMock(theme: theme, showLabels: false) }
                .frame(width: 176, height: 381)
                .rotationEffect(.degrees(8))
                .shadow(color: .black.opacity(0.5), radius: 26, y: 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .offset(x: 28, y: phoneTop)
            if bleed {
                // Keeps the white header readable on pale art.
                LinearGradient(stops: [.init(color: .black.opacity(0.5), location: 0), .init(color: .clear, location: 0.28)],
                               startPoint: .top, endPoint: .bottom)
            }
            LinearGradient(stops: [.init(color: .clear, location: 0.45), .init(color: .black.opacity(0.8), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 6) {
                Kicker(text: current ? "In use" : "Featured")
                Text(theme.name)
                    .font(bleed ? PosterType.title(theme.fontDesign) : .system(size: 32, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.7)
                Text(theme.vibe).font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.8)).lineLimit(1)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, textBottom)
            .padding(.top, 20)
        }
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.white.opacity(bleed ? 0 : 0.12), lineWidth: 1))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Featured: \(theme.name). \(theme.vibe)")
    }
}

// MARK: - Detail

struct ThemeDetailView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    let theme: PlugdTheme
    /// Themes to swipe through left and right; empty means just this one.
    var queue: [PlugdTheme] = []
    @State private var page = 0
    @State private var applyAll = false
    /// Theme swiped to, if any.
    @State private var shown: PlugdTheme? = nil

    private var cur: PlugdTheme { shown ?? theme }

    var body: some View {
        let t = cur
        ZStack {
            (t.isDark ? t.c0 : t.c0.mix(with: .black, by: 0.82)).ignoresSafeArea()
            // The theme's own art fills the sheet, softened so the phone stays the hero.
            ThemeArt(theme: t).blur(radius: 34).opacity(t.isDark ? 0.7 : 0.5).ignoresSafeArea()
            let fade: Color = (t.isDark ? t.c0 : Color.black).opacity(0.9)
            LinearGradient(colors: [Color.black.opacity(0.25), Color.black.opacity(0.55), fade],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            ScrollViewReader { proxy in
            ScrollView(.vertical) {
                VStack(spacing: 28) {
                    phonePreview(t)

                    // Swipe the title block left or right to move to the next theme.
                    VStack(spacing: 16) {
                        HStack(alignment: .center, spacing: 6) {
                            if canStep { stepButton("chevron.left", label: "Previous theme") { step(-1) } }
                            VStack(spacing: 8) {
                                Text(t.name).font(.system(size: 40, weight: .bold, design: t.fontDesign)).foregroundStyle(.white)
                                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                                Text(t.vibe).font(.system(size: 17, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                                if let c = t.credit { Text(c).font(.caption2).foregroundStyle(.white.opacity(0.45)) }
                            }
                            .frame(maxWidth: .infinity)
                            if canStep { stepButton("chevron.right", label: "Next theme") { step(1) } }
                        }

                        Text("\(AppCatalog.all.count) icons · \(t.hasPhotos ? "\(t.wallPhotos.count + 2) wallpapers" : "live wallpaper")")
                            .font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.7))
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            .background(Capsule().fill(.white.opacity(0.08)))
                    }
                    .contentShape(Rectangle())
                    .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { v in swiped(v.translation) })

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
                            HStack(alignment: .top, spacing: 12) {
                                if Cutouts.image(t, 1) != nil {
                                    StickerFace(theme: t).frame(width: 130, height: 130)
                                    if Cutouts.image(t, 3) != nil { StickerFace(theme: t, variant: 3).frame(width: 130, height: 130) }
                                    if Cutouts.image(t, 4) != nil || Cutouts.image(t, 3) != nil {
                                        ShelfFace(theme: t).frame(width: 276, height: 130)
                                            .background(t.wallPhoto(0).map { Image(uiImage: $0).resizable().scaledToFill().blur(radius: 6) }.map { AnyView($0) } ?? AnyView(t.c0))
                                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                    }
                                    if let tile = ArtTileImage(theme: t) {
                                        tile.frame(width: 276, height: 130)
                                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                    }
                                    // Desk accessories: tear-off calendar, alarm clock and cork board, standing on the theme's wallpaper.
                                    Group {
                                        DatePadFace(theme: t, date: .now).padding(-14).frame(width: 130, height: 130)
                                        AlarmClockFace(theme: t, date: .now).padding(-14).frame(width: 130, height: 130)
                                        if Cutouts.image(t, 7) != nil { CorkBoardFace(theme: t).padding(-14).frame(width: 276, height: 290).scaleEffect(130.0 / 290.0).frame(width: 124, height: 130) }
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
                            wallThumb("Home & Lock") { ThemeArt(theme: t) }
                            if Cutouts.image(t, 1) != nil {
                                wallThumb("Floating Lock") { ThemeArt(theme: t, variant: ThemeArt.objectDepthPreview) }
                            }
                            wallThumb("Live: \(t.liveScene.label)") { LiveSceneView(scene: t.liveScene, theme: t, fps: 20, object: Cutouts.image(t, 1) != nil) }
                            if let extra = t.wallPhotos.dropFirst().first {
                                Button {
                                    Task {
                                        do {
                                            try await WallpaperMaker.save(WallSpec(themeID: t.id, style: t.wallStyle, variant: 1))
                                            Haptics.success(); app.flash("Wallpaper saved to Photos")
                                        } catch { app.flash(error.localizedDescription) }
                                    }
                                } label: {
                                    wallThumb(extra.contains("_k") ? "Scrapbook" : "Alternate") { ThemeArt(theme: t, variant: 1) }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            Task {
                                do {
                                    try await WallpaperMaker.save(WallSpec(themeID: t.id, style: t.wallStyle, variant: 0))
                                    app.flash("Wallpaper saved to Photos")
                                } catch { app.flash(error.localizedDescription) }
                            }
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
                Haptics.tap(.medium)
                if app.themeID != cur.id { app.apply(cur) }
                applyAll = true
            } label: {
                Label(app.themeID == cur.id ? "Home Screen setup" : "Use this theme", systemImage: "checkmark.circle")
            }
            .buttonStyle(PrimaryButtonStyle(theme: cur.forcedDark, big: true))
            .accessibilityIdentifier("plugd.theme.apply")
            .padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 6)
            .background(LinearGradient(colors: [.clear, Color.black.opacity(0.85)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $applyAll) { ApplyAllSheet(theme: cur).environmentObject(app) }
        .onAppear { if Snapshot.screen == "apply-all" { applyAll = true } }
    }

    /// Label both previews explicitly; swiping and tapping share the same selection.
    private func phonePreview(_ t: PlugdTheme) -> some View {
        VStack(spacing: 12) {
            TabView(selection: $page) {
                PhoneFrame { HomeScreenMock(theme: t) }
                    .aspectRatio(1.0 / 2.16, contentMode: .fit)
                    .padding(.horizontal, 60)
                    .tag(0)
                // Setup saves the primary still for Home and Lock. The scrapbook is a separate choice below.
                PhoneFrame { ZStack { ThemeArt(theme: t); LockScreenMock(theme: t) } }
                    .aspectRatio(1.0 / 2.16, contentMode: .fit)
                    .padding(.horizontal, 60)
                    .tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 400)
            .overlay(alignment: .topLeading) {
                Button { dismiss() } label: { GlassIcon(symbol: "xmark") }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Close")
            }
            .overlay(alignment: .topTrailing) {
                VStack(spacing: 10) {
                    if let link = t.shareURL {
                        ShareLink(item: link, subject: Text("\(t.name) for Plugd"), message: Text("Open this on your iPhone to get my \(t.name) theme in Plugd.")) {
                            GlassIcon(symbol: "square.and.arrow.up")
                        }
                        .accessibilityLabel("Share theme")
                    }
                    Button { Haptics.tap(); app.toggleFavorite(t.id) } label: {
                        GlassIcon(symbol: app.favorites.contains(t.id) ? "heart.fill" : "heart")
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(app.favorites.contains(t.id) ? "Remove saved theme" : "Save theme")
                }
            }
            Picker("Screen preview", selection: $page) {
                Text("Home Screen").tag(0)
                Text("Lock Screen").tag(1)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 300)
        }
    }

    private var canStep: Bool { queue.count > 1 }

    /// Next (+1) or previous (-1) theme in the queue, wrapping round.
    private func step(_ by: Int) {
        guard canStep else { return }
        let id = cur.id
        let i = queue.firstIndex { $0.id == id } ?? 0
        let n = queue.count
        let next = queue[((i + by) % n + n) % n]
        Haptics.select()
        withAnimation(.snappy) {
            shown = next
            page = 0
        }
    }

    private func swiped(_ d: CGSize) {
        let dx = Double(d.width)
        let dy = Double(d.height)
        guard abs(dx) > 60, abs(dx) > abs(dy) * 1.5 else { return }
        step(dx < 0 ? 1 : -1)
    }

    private func stepButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 36, height: 36)
                .background(Circle().fill(.white.opacity(0.1)))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }

    private func section<C: View>(_ title: String, action: String?, run: @escaping () -> Void, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(size: 24, weight: .bold, design: cur.fontDesign)).foregroundStyle(.white)
                Spacer()
                if let action {
                    Button(action) { Haptics.tap(); run() }.font(.subheadline.weight(.semibold)).foregroundStyle(cur.accent)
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

// MARK: - Moods and search

/// A collection worked out from a theme's tags, its words and whether it is dark.
struct ThemeMood: Identifiable, Sendable {
    let name: String
    let symbol: String
    var tags: [String] = []
    var words: [String] = []
    /// Set for Dark and Light: matches on the theme's base only.
    var dark: Bool? = nil
    var id: String { name }

    func matches(_ t: PlugdTheme) -> Bool {
        if let dark { return t.isDark == dark }
        if t.tags.contains(where: { tags.contains($0) }) { return true }
        let text = (t.name + " " + t.vibe + " " + t.id).lowercased()
        return words.contains { text.contains($0) }
    }

    static func named(_ name: String) -> ThemeMood? { all.first { $0.name == name } }

    static let all: [ThemeMood] = [
        ThemeMood(name: "Cozy", symbol: "cup.and.saucer.fill", tags: ["Cozy"],
                  words: ["cozy", "cocoa", "cabin", "lodge", "fire", "gingerbread", "espresso", "latte", "mocha", "twinkle", "rainy", "harvest", "wool", "cream", "candle", "bulbs"]),
        ThemeMood(name: "Neon", symbol: "bolt.fill", tags: ["Neon"],
                  words: ["neon", "glow", "synth", "vapor", "arcade", "cyber", "light trails"]),
        ThemeMood(name: "Snowy", symbol: "snowflake", tags: ["Winter", "Christmas"],
                  words: ["snow", "ice", "frost", "arctic", "winter", "northpole", "alpine", "nord"]),
        ThemeMood(name: "Seasonal", symbol: "leaf.fill", tags: ["Seasonal", "Christmas", "Spring"],
                  words: ["christmas", "pumpkin", "haunt", "harvest", "maple", "love", "bloom", "countdown"]),
        ThemeMood(name: "Nature", symbol: "tree.fill", tags: ["Nature"],
                  words: ["forest", "pine", "moss", "leaves", "ocean", "water", "koi", "rainforest", "alpine", "tulip", "petal", "matcha", "tropical", "lagoon", "desert", "volcano", "thunder", "jellyfish"]),
        ThemeMood(name: "Space", symbol: "moon.stars.fill", tags: ["Space"],
                  words: ["star", "galaxy", "milky", "space", "borealis", "northern lights"]),
        ThemeMood(name: "Anime-style", symbol: "sparkles",
                  words: ["sakura", "blossom", "tokyo", "kanagawa", "lantern", "koi", "kawaii"]),
        ThemeMood(name: "Gaming", symbol: "gamecontroller.fill", tags: ["Gaming"],
                  words: ["pixel", "arcade", "block", "8-bit", "quest", "handheld", "coin-op"]),
        ThemeMood(name: "Retro", symbol: "tv.fill",
                  words: ["retro", "synth", "vapor", "8-bit", "'84", "scanline", "handheld", "gruvbox", "arcade"]),
        ThemeMood(name: "Pastel", symbol: "paintpalette.fill", tags: ["Soft"],
                  words: ["pastel", "lilac", "lavender", "blush", "candy", "bubblegum"]),
        ThemeMood(name: "Dark", symbol: "moon.fill", dark: true),
        ThemeMood(name: "Light", symbol: "sun.max.fill", dark: false),
    ]
}

/// Search that knows names, words, tags, moods and the colours in each palette ("pink", "snow", "dark").
enum ThemeSearch {
    static func matches(_ t: PlugdTheme, query: String) -> Bool {
        let tokens = words(in: query)
        guard !tokens.isEmpty else { return true }
        var hay = Set(words(in: t.name + " " + t.vibe + " " + t.tags.joined(separator: " ")))
        hay.insert(t.id.lowercased())
        for m in ThemeMood.all where m.matches(t) { hay.formUnion(words(in: m.name)) }
        hay.formUnion(colorWords(t.palette + [t.accentHex]))
        // Every word typed must start some word of the theme.
        return tokens.allSatisfy { tok in hay.contains { $0.hasPrefix(tok) } }
    }

    static func words(in s: String) -> [String] {
        s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// Plain colour names for hex colours, from hue, saturation and brightness.
    static func colorWords(_ hexes: [String]) -> Set<String> {
        var out = Set<String>()
        for hex in hexes {
            var s = hex
            if s.hasPrefix("#") { s.removeFirst() }
            guard s.count == 6, let v = UInt32(s, radix: 16) else { continue }
            let r = Double((v >> 16) & 0xFF) / 255
            let g = Double((v >> 8) & 0xFF) / 255
            let b = Double(v & 0xFF) / 255
            let mx = max(r, g, b)
            let d = mx - min(r, g, b)
            let sat = mx == 0 ? 0 : d / mx
            if mx < 0.14 { out.insert("black"); continue }
            if sat < 0.15 {
                if mx > 0.85 { out.insert("white") } else { out.formUnion(["grey", "gray", "silver"]) }
                continue
            }
            var h: Double
            if mx == r { h = (g - b) / d } else if mx == g { h = (b - r) / d + 2 } else { h = (r - g) / d + 4 }
            h *= 60
            if h < 0 { h += 360 }
            switch h {
            case ..<15: out.insert("red")
            case ..<40: out.insert(mx < 0.55 ? "brown" : "orange")
            case ..<65: out.formUnion(["yellow", "gold"])
            case ..<165: out.insert("green")
            case ..<195: out.formUnion(["teal", "cyan", "aqua"])
            case ..<255: out.insert("blue")
            case ..<290: out.formUnion(["purple", "violet", "lilac"])
            case ..<345: out.formUnion(["pink", "magenta"])
            default: out.insert("red")
            }
        }
        return out
    }
}
