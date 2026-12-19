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
    @State private var showSigningHelp = false
    @State private var seasonOpen: PlugdTheme?
    @State private var photoMaker = false
    @State private var studio = false
    @State private var mixer = false
    @State private var applyAll = false
    @State private var setPick: PhotosPickerItem?
    @State private var setPhoto: IdentifiedPhoto?
    @State private var createPage: Int? = 0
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
                            // Fills the screen like an onboarding page, leaving the next header peeking.
                            hero(t, top: geo.safeAreaInsets.top, screen: geo.size.height, width: geo.size.width)
                            VStack(alignment: .leading, spacing: 40) {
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
            .sheet(isPresented: $showSigningHelp) {
                if let expiry = ProvisionInfo.expiry { SigningHelpSheet(expiry: expiry) }
            }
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

    /// The theme in use as a full-screen poster, paced like the onboarding pages:
    /// slow-breathing art, one big name, one main button. A new theme slides in from the right.
    private func hero(_ t: PlugdTheme, top: CGFloat, screen: CGFloat, width: CGFloat) -> some View {
        let compact = width < 390 || screen < 700
        let height = max(screen + top - 84, compact ? 540 : 600)
        let phoneWidth: CGFloat = compact ? 108 : 136
        let still = reduceMotion
        let page: Animation? = still ? nil : Animation.smooth(duration: 0.55)
        return ZStack(alignment: .bottomLeading) {
            ZStack { ThemeArt(theme: t).id(t.id).transition(.opacity) }
                .animation(still ? nil : .smooth(duration: 0.6), value: t.id)
                .breathing(!still && !Snapshot.isOn)
                // Slow parallax on scroll; pulled down, the art stretches to fill the gap.
                // Reduce Motion: the art scrolls with the page without parallax or stretch.
                .visualEffect { content, proxy in
                    let y: CGFloat = proxy.frame(in: .scrollView).minY
                    let dy: CGFloat = still ? 0 : (y < 0 ? -y * 0.35 : -y)
                    let s: CGFloat = !still && y > 0 ? 1 + y / 300 : 1
                    return content.offset(y: dy).scaleEffect(s, anchor: .top)
                }
            LinearGradient(stops: heroStops(t), startPoint: .top, endPoint: .bottom)

            ZStack {
                PhoneFrame(corner: 24) { HomeScreenMock(theme: t, showLabels: false) }
                    .frame(width: phoneWidth, height: phoneWidth * 2.16)
                    .rotationEffect(.degrees(compact ? 4 : 6))
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 14)
                    .id(t.id)
                    .transition(.posterPage)
            }
            .animation(page, value: t.id)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .padding(.top, top + (compact ? 68 : 90))
            .padding(.trailing, compact ? 23 : 26)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: compact ? 14 : 22) {
                ZStack(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 8) {
                        Kicker(text: "Now using")
                        Text(t.name)
                            .font(compact ? PosterType.title(t.fontDesign) : PosterType.display(t.fontDesign))
                            .foregroundStyle(.white)
                            .lineLimit(2).minimumScaleFactor(0.55)
                        Text(t.vibe)
                            .font(PosterType.lede)
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(compact ? 2 : 1)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .id(t.id)
                    .transition(.posterPage)
                }
                .animation(page, value: t.id)
                .shadow(color: .black.opacity(0.35), radius: 12)
                .accessibilityElement(children: .combine)
                statusLine(t)
                HStack(spacing: 10) {
                    Button { Haptics.tap(.medium); applyAll = true } label: {
                        Label("Home Screen setup", systemImage: "rectangle.grid.2x2")
                    }
                    .buttonStyle(PrimaryButtonStyle(theme: t.forcedDark, big: true))
                    .accessibilityIdentifier("plugd.home.setup")
                    Button { shuffle() } label: { GlassIcon(symbol: "shuffle", size: 58) }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Random theme")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, compact ? 24 : 34)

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
        .frame(height: height)
        // Clip the sides and bottom only, so the stretch can reach above the top.
        .mask(Rectangle().padding(.top, -800))
    }

    /// Dark scrim behind the white text. Light themes fade from the art straight into the page,
    /// so the scrim never mixes with a pale background into grey.
    private func heroStops(_ t: PlugdTheme) -> [Gradient.Stop] {
        let top: [Gradient.Stop] = [.init(color: .black.opacity(0.45), location: 0),
                                    .init(color: .clear, location: 0.2),
                                    .init(color: .clear, location: 0.42)]
        if t.isDark {
            return top + [.init(color: .black.opacity(0.65), location: 0.8), .init(color: t.c0, location: 1)]
        }
        return top + [.init(color: .black.opacity(0.6), location: 0.78),
                      .init(color: .black.opacity(0.25), location: 0.93),
                      .init(color: t.c0, location: 1)]
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"
    }

    // MARK: Status

    /// Battery and sideload days as one quiet line on the poster, not a box.
    private func statusLine(_ t: PlugdTheme) -> some View {
        let days = ProvisionInfo.daysLeft
        let warn = (days ?? 9) <= 1
        let pct = "\(Int((battery.level * 100).rounded()))%"
        let label = batteryLabel
        let power = label == "Battery" ? pct : "\(pct) · \(label)"
        let signTint: Color = warn ? Color.orange : Color.white.opacity(0.8)
        return HStack(spacing: 18) {
            Button { Haptics.tap(); app.tab = .charge } label: {
                Label(power, systemImage: battery.isCharging ? "bolt.fill" : "battery.75").hitTarget()
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Battery \(power)")
            if let days {
                Button { showSigningHelp = true } label: {
                    Label(warn ? "Re-sign now" : "\(days)d to re-sign", systemImage: "info.circle")
                        .foregroundStyle(signTint)
                        .hitTarget()
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(warn ? "Renew Plugd signing" : "Plugd signing, \(days) days left")
                .accessibilityHint("Shows the expiration date and how to renew on your computer")
                .accessibilityIdentifier("home-signing-help")
            }
        }
        .font(.system(size: 14, weight: .semibold, design: t.fontDesign))
        .foregroundStyle(Color.white.opacity(0.8))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.vertical, -10) // keep the line tight; the battery tap area stays 44pt
    }

    private var batteryLabel: String {
        // Short form ("Full 1h 20m") so wide theme fonts still fit the line.
        if let m = battery.minutesToFull {
            let mins = Int(m.rounded())
            return mins < 60 ? "Full in \(mins)m" : "Full \(mins / 60)h \(mins % 60)m"
        }
        return battery.isFull ? "Full" : "Battery"
    }

    // MARK: Create

    /// The making tools as full-width posters you page through, with onboarding's dots under them.
    private func createRow(_ t: PlugdTheme) -> some View {
        VStack(spacing: 16) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    createCard(t, "Object Studio", symbol: "person.crop.rectangle.stack.fill", object: t, art: t) { studio = true }
                        .id(0)
                    createCard(t, "Mix themes", symbol: "square.stack.3d.up.fill", object: ThemeLibrary.theme(id: "goldRush"), art: ThemeLibrary.theme(id: "tokyoNeon")) { mixer = true }
                        .id(1)
                    PhotosPicker(selection: $setPick, matching: .images) {
                        createFace(t, "Photo icons", symbol: "photo.fill", object: nil, art: t)
                    }
                    .buttonStyle(PressStyle())
                    .containerRelativeFrame(.horizontal)
                    .id(2)
                    createCard(t, "Theme from anything", symbol: "wand.and.stars", object: nil, art: ThemeLibrary.theme(id: "northPole")) { photoMaker = true }
                        .id(3)
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $createPage)
            .scrollClipDisabled()
            PageDots(count: 4, index: createPage ?? 0, color: t.ink)
        }
    }

    private func createCard(_ t: PlugdTheme, _ title: String, symbol: String, object: PlugdTheme?, art: PlugdTheme, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: { createFace(t, title, symbol: symbol, object: object, art: art) }
            .buttonStyle(PressStyle())
            .containerRelativeFrame(.horizontal)
    }

    private func createFace(_ t: PlugdTheme, _ title: String, symbol: String, object: PlugdTheme?, art: PlugdTheme) -> some View {
        ZStack(alignment: .bottomLeading) {
            ThemeArt(theme: art, variant: 0)
            if let object, let o = Cutouts.trimmed(object, object.id == "heroSplash" ? 3 : 1) {
                Image(uiImage: o).resizable().scaledToFit()
                    .frame(width: 210, height: 190)
                    .shadow(color: .black.opacity(0.5), radius: 18, y: 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, 28)
            } else if object == nil, title == "Photo icons" {
                HStack(spacing: 14) {
                    ForEach(Array(icons.selectedApps.prefix(3))) { a in
                        IconMakerFace(look: .logo, photo: art.widgetPhoto(0) ?? UIImage(), cutout: nil, app: a, theme: art, side: 70)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .shadow(color: .black.opacity(0.35), radius: 10, y: 5)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 64)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .center, endPoint: .bottom)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: symbol).font(.system(size: 18, weight: .bold))
                Text(title).font(PosterType.card(t.fontDesign)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Image(systemName: "arrow.right").font(.system(size: 16, weight: .heavy)).opacity(0.8)
            }
            .foregroundStyle(.white)
            .padding(22)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 320)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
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
                            Text(th.name).font(.system(size: 19, weight: .bold, design: th.fontDesign)).foregroundStyle(.white)
                                .lineLimit(2).padding(16)
                        }
                        .frame(width: 176, height: 300)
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
                                        .strokeBorder(t.accent, lineWidth: f.id == app.themeID ? 3 : 0))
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

private struct SigningHelpSheet: View {
    let expiry: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Signed until") {
                    Text(expiry.formatted(date: .abbreviated, time: .shortened))
                        .font(.headline)
                        .accessibilityIdentifier("signing-expiry-date")
                    Text("This date is for Plugd’s app signing, not your themes. iOS may stop opening Plugd after this date until you renew it.")
                }
                Section("Renew on Windows") {
                    Text("If you installed with Sideloadly, connect your iPhone to your PC with USB and load Plugd.ipa in Sideloadly.")
                    Text("Select your iPhone. Use the same Apple Account and bundle ID you used to install Plugd, then press Start.")
                    Text("Install over the existing copy. Don’t delete Plugd: that can remove your saved themes and settings.")
                }
                Section("Already use Wi-Fi refresh?") {
                    Text("Keep your PC awake with the Sideloadly background helper running and both devices on the same network. Use USB if Wi-Fi refresh isn’t working.")
                }
            }
            .navigationTitle("App signing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
