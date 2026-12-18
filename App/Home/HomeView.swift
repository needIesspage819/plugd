import SwiftUI
import PhotosUI

/// Reads when the sideload signing runs out (free Apple ID = 7 days).
enum ProvisionInfo {
    static let expiry: Date? = {
        if Snapshot.isOn { return Date().addingTimeInterval(5 * 86400 + 3600 * 5) }
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .isoLatin1),
              let start = text.range(of: "<?xml"),
              let end = text.range(of: "</plist>") else { return nil }
        let xml = String(text[start.lowerBound..<end.upperBound])
        guard let plist = try? PropertyListSerialization.propertyList(from: Data(xml.utf8), format: nil) as? [String: Any] else { return nil }
        return plist["ExpirationDate"] as? Date
    }()

    static var daysLeft: Int? {
        guard let expiry else { return nil }
        return Calendar.current.dateComponents([.day], from: Date(), to: expiry).day
    }
}

struct HomeView: View {
    @EnvironmentObject var app: AppState
    @ObservedObject var battery = BatteryMonitor.shared
    @ObservedObject var icons = IconStore.shared
    @State private var showSettings = false
    @State private var seasonOpen: PlugdTheme?
    @State private var photoMaker = false
    @State private var studio = false
    @State private var mixer = false
    @State private var applyAll = false
    @State private var setPick: PhotosPickerItem?
    @State private var setPhoto: IdentifiedPhoto?
    @Namespace private var zoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let t = app.theme
        NavigationStack {
            GeometryReader { geo in
                ZStack(alignment: .top) {
                    ScreenBackground(theme: t)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 34) {
                            hero(t, top: geo.safeAreaInsets.top)
                            VStack(alignment: .leading, spacing: 34) {
                                statusStrip(t)
                                VStack(alignment: .leading, spacing: 14) {
                                    SectionHeader(theme: t, title: "Create")
                                    createRow(t)
                                }
                                VStack(alignment: .leading, spacing: 14) {
                                    SectionHeader(theme: t, title: seasonTitle, action: "All") { app.tab = .themes }
                                    seasonRow(t)
                                }
                                if !recentThemes.isEmpty {
                                    VStack(alignment: .leading, spacing: 14) {
                                        SectionHeader(theme: t, title: "Recent")
                                        themeStrip(t, recentThemes)
                                    }
                                }
                                if !favoriteThemes.isEmpty {
                                    VStack(alignment: .leading, spacing: 14) {
                                        SectionHeader(theme: t, title: "Saved", action: "All") { app.tab = .themes }
                                        themeStrip(t, favoriteThemes)
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                            Spacer(minLength: 100)
                        }
                    }
                    .scrollIndicators(.hidden)
                    .ignoresSafeArea(edges: .top)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showSettings) { SettingsView().environmentObject(app) }
            .sheet(isPresented: $photoMaker) { PhotoThemeMaker().environmentObject(app) }
            .sheet(isPresented: $mixer) { ThemeMixerSheet(start: t).environmentObject(app) }
            .sheet(isPresented: $applyAll) { ApplyAllSheet(theme: t).environmentObject(app) }
            .sheet(item: $setPhoto) { p in PhotoSetSheet(photo: p.image, store: icons, theme: t) }
            .fullScreenCover(isPresented: $studio) { ObjectStudio().environmentObject(app) }
            .onChange(of: setPick) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = PhotoBank.thumbnail(data, maxSide: 1600) {
                        setPhoto = IdentifiedPhoto(image: img)
                    }
                    setPick = nil
                }
            }
            .onAppear { if Snapshot.screen == "settings" { showSettings = true } }
        }
    }

    // MARK: Hero

    /// The theme in use, full-bleed under the status bar, like the onboarding pages.
    private func hero(_ t: PlugdTheme, top: CGFloat) -> some View {
        let still = reduceMotion
        return ZStack(alignment: .bottomLeading) {
            ZStack { ThemeArt(theme: t).id(t.id).transition(.opacity) }
                .animation(.smooth(duration: 0.6), value: t.id)
                // Slow parallax on scroll; pulled down, the art stretches to fill the gap.
                // Reduce Motion: the art scrolls with the page, but still fills a pull-down.
                .visualEffect { content, proxy in
                    let y: CGFloat = proxy.frame(in: .scrollView).minY
                    let dy: CGFloat = y < 0 ? (still ? 0 : -y * 0.35) : -y
                    let s: CGFloat = y > 0 ? 1 + y / 300 : 1
                    return content.offset(y: dy).scaleEffect(s, anchor: .top)
                }
            LinearGradient(stops: [.init(color: .black.opacity(0.45), location: 0),
                                   .init(color: .clear, location: 0.22),
                                   .init(color: .clear, location: 0.42),
                                   .init(color: .black.opacity(0.6), location: 0.86),
                                   .init(color: t.c0, location: 1)],
                           startPoint: .top, endPoint: .bottom)

            PhoneFrame(corner: 22) { HomeScreenMock(theme: t, showLabels: false) }
                .frame(width: 122, height: 264)
                .rotationEffect(.degrees(6))
                .shadow(color: .black.opacity(0.45), radius: 24, y: 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, top + 86)
                .padding(.trailing, 26)

            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Kicker(text: "Now using")
                    Text(t.name)
                        .font(.system(size: 44, weight: .bold, design: t.fontDesign))
                        .foregroundStyle(.white)
                        .lineLimit(2).minimumScaleFactor(0.6)
                    Text(t.vibe).font(.system(size: 17, weight: .medium)).foregroundStyle(.white.opacity(0.8)).lineLimit(1)
                }
                .shadow(color: .black.opacity(0.35), radius: 12)
                HStack(spacing: 10) {
                    Button { Haptics.tap(.medium); applyAll = true } label: {
                        Label("Put on my phone", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(PrimaryButtonStyle(theme: t.forcedDark))
                    Button { shuffle() } label: { GlassIcon(symbol: "shuffle", size: 52) }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Random theme")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)

            HStack {
                Image("PlugdLogo").resizable().frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
                Text(greeting).font(.system(size: 16, weight: .semibold, design: t.fontDesign)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.4), radius: 6)
                Spacer()
                Button { Haptics.tap(); showSettings = true } label: { GlassIcon(symbol: "gearshape.fill") }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Settings")
            }
            .padding(.horizontal, 20)
            .padding(.top, top + 6)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(height: top + 560)
        // Clip the sides and bottom only, so the stretch can reach above the top.
        .mask(Rectangle().padding(.top, -800))
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"
    }

    // MARK: Status

    /// Battery and sideload days in one quiet strip.
    private func statusStrip(_ t: PlugdTheme) -> some View {
        let days = ProvisionInfo.daysLeft
        let warn = (days ?? 9) <= 1
        return HStack(spacing: 0) {
            Button { Haptics.tap(); app.tab = .charge } label: {
                statusCell(t, symbol: battery.isCharging ? "bolt.fill" : "battery.75", tint: t.accent,
                           value: "\(Int((battery.level * 100).rounded()))%",
                           label: batteryLabel)
            }
            .buttonStyle(PressStyle())
            Rectangle().fill(t.ink.opacity(0.1)).frame(width: 1, height: 44)
            statusCell(t, symbol: "signature", tint: warn ? .orange : t.accent,
                       value: days.map { "\(max($0, 0))d" } ?? "OK",
                       label: days == nil ? "No expiry" : warn ? "Re-sign now" : "to re-sign")
                .accessibilityElement(children: .combine)
        }
        .card(t, padding: 18, radius: 26)
    }

    private var batteryLabel: String {
        // Short form ("Full 1h 20m") so wide theme fonts still fit half the strip.
        if let m = battery.minutesToFull {
            let mins = Int(m.rounded())
            return mins < 60 ? "Full in \(mins)m" : "Full \(mins / 60)h \(mins % 60)m"
        }
        return battery.isFull ? "Full" : "Battery"
    }

    private func statusCell(_ t: PlugdTheme, symbol: String, tint: Color, value: String, label: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 16, weight: .bold)).foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(Circle().fill(tint.opacity(0.15)))
            VStack(alignment: .leading, spacing: 1) {
                Text(value).font(.system(size: 24, weight: .bold, design: t.fontDesign)).foregroundStyle(t.ink).monospacedDigit()
                Text(label).font(.caption.weight(.medium)).foregroundStyle(t.inkSoft).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    // MARK: Create

    /// Big photo cards for the making tools.
    private func createRow(_ t: PlugdTheme) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                createCard(t, "Object Studio", symbol: "person.crop.rectangle.stack.fill", object: t, art: t) { studio = true }
                createCard(t, "Mix themes", symbol: "square.stack.3d.up.fill", object: ThemeLibrary.theme(id: "goldRush"), art: ThemeLibrary.theme(id: "tokyoNeon")) { mixer = true }
                PhotosPicker(selection: $setPick, matching: .images) {
                    createFace(t, "Photo icons", symbol: "photo.fill", object: nil, art: t)
                }
                .buttonStyle(PressStyle())
                createCard(t, "Theme from anything", symbol: "wand.and.stars", object: nil, art: ThemeLibrary.theme(id: "northPole")) { photoMaker = true }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }

    private func createCard(_ t: PlugdTheme, _ title: String, symbol: String, object: PlugdTheme?, art: PlugdTheme, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: { createFace(t, title, symbol: symbol, object: object, art: art) }
            .buttonStyle(PressStyle())
    }

    private func createFace(_ t: PlugdTheme, _ title: String, symbol: String, object: PlugdTheme?, art: PlugdTheme) -> some View {
        ZStack(alignment: .bottomLeading) {
            ThemeArt(theme: art, variant: 0)
            if let object, let o = Cutouts.trimmed(object, object.id == "heroSplash" ? 3 : 1) {
                Image(uiImage: o).resizable().scaledToFit()
                    .frame(width: 150, height: 140)
                    .shadow(color: .black.opacity(0.5), radius: 14, y: 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, 22)
            } else if object == nil, title == "Photo icons" {
                HStack(spacing: 10) {
                    ForEach(Array(icons.selectedApps.prefix(3))) { a in
                        IconMakerFace(look: .logo, photo: art.widgetPhoto(0) ?? UIImage(), cutout: nil, app: a, theme: art, side: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 48)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .center, endPoint: .bottom)
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 14, weight: .bold))
                Text(title).font(.system(size: 18, weight: .bold, design: t.fontDesign)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(.white)
            .padding(16)
        }
        .frame(width: 210, height: 270)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
    }

    /// What's in season right now, by month.
    private var seasonTags: (String, [String]) {
        switch Calendar.current.component(.month, from: .now) {
        case 12: return ("Christmas picks", ["Christmas"])
        case 1: return ("Winter picks", ["countdown", "frostbite", "silentNight", "nord", "deepSpace"])
        case 2: return ("Valentine's picks", ["loveLetter", "crush", "candyPop", "stickerBomb"])
        case 3, 4, 5: return ("Spring picks", ["bloom", "cherryBlossom", "rainyDay", "catppuccinLatte", "matcha"])
        case 6, 7, 8: return ("Summer picks", ["poolDay", "tropical", "goldenHour", "candyPop"])
        case 10: return ("Halloween picks", ["pumpkinNight", "haunt", "villainHour", "dracula"])
        default: return ("Fall picks", ["harvest", "maple", "campfire", "gruvbox", "espresso"])
        }
    }
    private var seasonTitle: String { seasonTags.0 }
    private var seasonThemes: [PlugdTheme] {
        let keys = seasonTags.1
        if keys == ["Christmas"] { return ThemeLibrary.all.filter { $0.tags.contains("Christmas") } }
        return keys.map { ThemeLibrary.theme(id: $0) }
    }

    private func seasonRow(_ t: PlugdTheme) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 12) {
                ForEach(seasonThemes) { th in
                    Button { Haptics.tap(); seasonOpen = th } label: {
                        ZStack(alignment: .bottomLeading) {
                            LiveSceneView(scene: th.liveScene, theme: th, fps: 15)
                            LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
                            Text(th.name).font(.system(size: 17, weight: .bold, design: th.fontDesign)).foregroundStyle(.white)
                                .lineLimit(2).padding(14)
                        }
                        .frame(width: 150, height: 250)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Open \(th.name)")
                    .matchedTransitionSource(id: th.id, in: zoom)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
        .sheet(item: $seasonOpen) { th in
            ThemeDetailView(theme: th).environmentObject(app)
                .navigationTransition(.zoom(sourceID: th.id, in: zoom))
        }
    }

    private var recentThemes: [PlugdTheme] {
        app.recent.compactMap { id in app.allThemes.first { $0.id == id } }
    }

    private var favoriteThemes: [PlugdTheme] { app.allThemes.filter { app.favorites.contains($0.id) } }

    private func themeStrip(_ t: PlugdTheme, _ favs: [PlugdTheme]) -> some View {
        Group {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(favs) { f in
                        Button { Haptics.success(); app.apply(f) } label: {
                            VStack(spacing: 6) {
                                ThemeArt(theme: f).frame(width: 110, height: 190)
                                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .strokeBorder(f.id == app.themeID ? t.accent : Color.white.opacity(0.1), lineWidth: f.id == app.themeID ? 3 : 1))
                                Text(f.name).font(.system(size: 14, weight: .semibold, design: t.fontDesign)).foregroundStyle(t.ink).lineLimit(1).frame(width: 110)
                            }
                            .animation(Animation.select(reduceMotion), value: app.themeID)
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Use \(f.name)")
                        .accessibilityAddTraits(f.id == app.themeID ? .isSelected : [])
                    }
                }
            }
        }
    }

    private func shuffle() {
        let pool = app.allThemes.filter { $0.id != app.themeID }
        if let pick = pool.randomElement() { Haptics.success(); app.apply(pick) }
    }
}
