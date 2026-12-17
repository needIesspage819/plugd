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
    @State private var tipIndex = 0
    @State private var seasonOpen: PlugdTheme?
    @State private var photoMaker = false
    @State private var studio = false
    @State private var mixer = false
    @State private var setPick: PhotosPickerItem?
    @State private var setPhoto: IdentifiedPhoto?

    private let tips = [
        ("hand.tap.fill", "Hold any theme to save or apply it fast."),
        ("eye.slash.fill", "Turn on Hide names in Icons for a clean home screen."),
        ("bolt.fill", "Add the plug-in automation so Plugd opens when you charge."),
        ("photo.on.rectangle.angled", "Pick a charging wallpaper and it swaps when you plug in."),
        ("square.grid.2x2.fill", "Your own apps work too: tap Add app in Icons."),
        ("paintpalette.fill", "Tap + on Themes to make your own in a minute.")
    ]

    var body: some View {
        let t = app.theme
        NavigationStack {
            ZStack {
                ScreenBackground(theme: t)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header(t)
                        currentTheme(t)
                        HStack(spacing: 12) {
                            batteryCard(t)
                            signingCard(t)
                        }
                        SectionHeader(theme: t, title: "Create")
                        createRow(t)
                        SectionHeader(theme: t, title: "Quick actions")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            action(t, "Shuffle theme", "shuffle", "Try a random look") { shuffle() }
                            action(t, "Icon pack", "square.grid.2x2.fill", "\(icons.saved.selected.count) apps picked") { app.tab = .icons }
                            action(t, "Wallpapers", "photo.fill", "Made for \(t.name)") { app.tab = .walls }
                            action(t, "Charging", "bolt.fill", app.chargeStyle.label) { app.showCharging = true }
                        }
                        SectionHeader(theme: t, title: seasonTitle, action: "All") { app.tab = .themes }
                        seasonRow(t)
                        if !recentThemes.isEmpty {
                            SectionHeader(theme: t, title: "Recent", action: nil) {}
                            themeStrip(t, recentThemes)
                        }
                        SectionHeader(theme: t, title: "Favorites", action: app.favorites.isEmpty ? nil : "All") { app.tab = .themes }
                        favorites(t)
                        tip(t)
                        Spacer(minLength: 90)
                    }
                    .padding(.horizontal, 20).padding(.top, 8)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showSettings) { SettingsView().environmentObject(app) }
            .sheet(isPresented: $photoMaker) { PhotoThemeMaker().environmentObject(app) }
            .sheet(isPresented: $mixer) { ThemeMixerSheet(start: t).environmentObject(app) }
            .sheet(item: $setPhoto) { p in PhotoSetSheet(photo: p.image, store: icons, theme: t) }
            .fullScreenCover(isPresented: $studio) { ObjectStudio().environmentObject(app) }
            .onChange(of: setPick) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        setPhoto = IdentifiedPhoto(image: PhotoBank.downscale(img, maxSide: 1600))
                    }
                    setPick = nil
                }
            }
            .onAppear { if Snapshot.screen == "settings" { showSettings = true } }
        }
    }

    /// Big photo cards for the making tools.
    private func createRow(_ t: PlugdTheme) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                createCard(t, "Object Studio", "Lift anyone out of a photo and float them on your wallpaper.", object: t, art: t) { studio = true }
                createCard(t, "Mix themes", "Wallpaper, icons and objects from different themes.", object: ThemeLibrary.theme(id: "goldRush"), art: ThemeLibrary.theme(id: "tokyoNeon")) { mixer = true }
                PhotosPicker(selection: $setPick, matching: .images) {
                    createFace(t, "Photo icons", "One of your photos behind every app's real logo.", object: nil, art: t)
                }
                .buttonStyle(PressStyle())
                createCard(t, "Theme from anything", "Type a word or pick pics: wallpaper, icons, widgets, floating object.", object: nil, art: ThemeLibrary.theme(id: "northPole")) { photoMaker = true }
            }
        }
        .scrollClipDisabled()
    }

    private func createCard(_ t: PlugdTheme, _ title: String, _ text: String, object: PlugdTheme?, art: PlugdTheme, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: { createFace(t, title, text, object: object, art: art) }
            .buttonStyle(PressStyle())
    }

    private func createFace(_ t: PlugdTheme, _ title: String, _ text: String, object: PlugdTheme?, art: PlugdTheme) -> some View {
        ZStack(alignment: .bottomLeading) {
            ThemeArt(theme: art, variant: 0)
            if let object, let o = Cutouts.trimmed(object, object.id == "heroSplash" ? 3 : 1) {
                Image(uiImage: o).resizable().scaledToFit()
                    .frame(width: 120, height: 110)
                    .shadow(color: .black.opacity(0.5), radius: 10, y: 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, 14)
            } else if object == nil, title == "Photo icons" {
                HStack(spacing: 8) {
                    ForEach(Array(icons.selectedApps.prefix(3))) { a in
                        IconMakerFace(look: .logo, photo: art.widgetPhoto(0) ?? UIImage(), cutout: nil, app: a, theme: art, side: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 34)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 16, weight: .bold, design: t.fontDesign))
                Text(text).font(.system(size: 11.5)).opacity(0.85).lineLimit(2).multilineTextAlignment(.leading)
            }
            .foregroundStyle(.white)
            .padding(12)
        }
        .frame(width: 170, height: 220)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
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
                            LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                            Text(th.name).font(.system(size: 13, weight: .bold, design: th.fontDesign)).foregroundStyle(.white).padding(10)
                        }
                        .frame(width: 120, height: 160)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .scrollClipDisabled()
        .sheet(item: $seasonOpen) { th in ThemeDetailView(theme: th).environmentObject(app) }
    }

    private func header(_ t: PlugdTheme) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image("PlugdLogo").resizable().frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
            VStack(alignment: .leading, spacing: 0) {
                Text(greeting).font(.system(size: 14, weight: .medium, design: t.fontDesign)).foregroundStyle(t.inkSoft)
                Text("Plugd").font(.system(size: 30, weight: .bold, design: t.fontDesign)).foregroundStyle(t.ink)
            }
            Spacer()
            Button { Haptics.tap(); showSettings = true } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 18, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(t.ink.opacity(0.08)))
                    .foregroundStyle(t.ink)
            }
            .accessibilityLabel("Settings")
        }
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"
    }

    private func currentTheme(_ t: PlugdTheme) -> some View {
        Button { app.tab = .themes } label: {
            ZStack(alignment: .bottomLeading) {
                ThemeArt(theme: t).frame(height: 210)
                LinearGradient(stops: [.init(color: .clear, location: 0.25), .init(color: .black.opacity(0.45), location: 0.6), .init(color: .black.opacity(0.78), location: 1)], startPoint: .top, endPoint: .bottom)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("NOW USING").font(.system(size: 11, weight: .heavy)).foregroundStyle(.white.opacity(0.7))
                        Text(t.name).font(.system(size: 28, weight: .bold, design: t.fontDesign)).foregroundStyle(.white)
                        Text(t.vibe).font(.subheadline).foregroundStyle(.white.opacity(0.8))
                    }
                    Spacer()
                    HomeScreenMock(theme: t, showWallpaper: false, showLabels: false)
                        .frame(width: 92, height: 150)
                        .background(Color.black.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.3), lineWidth: 1))
                }
                .padding(18)
                .shadow(color: .black.opacity(0.35), radius: 10)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(PressStyle())
    }

    private func batteryCard(_ t: PlugdTheme) -> some View {
        Button { app.tab = .charge } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: battery.isCharging ? "bolt.fill" : "battery.75").foregroundStyle(t.accent)
                    Spacer()
                    Text(battery.isCharging ? ChargeMath.speed(rate: battery.rate).rawValue : "Battery")
                        .font(.caption.weight(.semibold)).foregroundStyle(t.inkSoft)
                }
                Text("\(Int((battery.level * 100).rounded()))%")
                    .font(.system(size: 34, weight: .bold, design: t.fontDesign)).foregroundStyle(t.ink).monospacedDigit()
                ProgressView(value: battery.level).tint(t.accent)
                Text(battery.minutesToFull.map { "Full in " + ChargeMath.timeText(minutes: $0) } ?? (battery.isFull ? "Full" : "Not charging"))
                    .font(.caption).foregroundStyle(t.inkSoft).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(t)
        }
        .buttonStyle(PressStyle())
    }

    private func signingCard(_ t: PlugdTheme) -> some View {
        let days = ProvisionInfo.daysLeft
        let warn = (days ?? 9) <= 1
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "signature").foregroundStyle(warn ? Color.orange : t.accent)
                Spacer()
                Text("Sideload").font(.caption.weight(.semibold)).foregroundStyle(t.inkSoft)
            }
            Text(days.map { "\(max($0, 0))d" } ?? "OK")
                .font(.system(size: 34, weight: .bold, design: t.fontDesign)).foregroundStyle(warn ? Color.orange : t.ink)
            ProgressView(value: Double(max(0, min(days ?? 7, 7))), total: 7).tint(warn ? .orange : t.accent)
            Text(days == nil ? "No expiry found" : warn ? "Re-sign in Sideloadly" : "until re-sign")
                .font(.caption).foregroundStyle(t.inkSoft).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(t)
        .accessibilityElement(children: .combine)
    }

    private func action(_ t: PlugdTheme, _ title: String, _ symbol: String, _ sub: String, _ run: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); run() } label: {
            VStack(alignment: .leading, spacing: 10) {
                IconBadge(theme: t, symbol: symbol)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(.subheadline, design: t.fontDesign, weight: .semibold)).foregroundStyle(t.ink)
                    Text(sub).font(.caption).foregroundStyle(t.inkSoft).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(t, padding: 14)
        }
        .buttonStyle(PressStyle())
    }

    private var recentThemes: [PlugdTheme] {
        app.recent.compactMap { id in app.allThemes.first { $0.id == id } }
    }

    @ViewBuilder
    private func favorites(_ t: PlugdTheme) -> some View {
        let favs = app.allThemes.filter { app.favorites.contains($0.id) }
        if favs.isEmpty {
            Text("Hold a theme and tap Save to keep it here.")
                .font(.subheadline).foregroundStyle(t.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(t)
        } else {
            themeStrip(t, favs)
        }
    }

    private func themeStrip(_ t: PlugdTheme, _ favs: [PlugdTheme]) -> some View {
        Group {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(favs) { f in
                        Button { app.apply(f) } label: {
                            VStack(spacing: 6) {
                                ThemeArt(theme: f).frame(width: 84, height: 120)
                                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .strokeBorder(f.id == app.themeID ? t.accent : .clear, lineWidth: 2.5))
                                Text(f.name).font(.caption.weight(.semibold)).foregroundStyle(t.ink).lineLimit(1).frame(width: 84)
                            }
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
        }
    }

    private func tip(_ t: PlugdTheme) -> some View {
        let tip = tips[tipIndex % tips.count]
        return Button { withAnimation(.snappy) { tipIndex += 1 } } label: {
            HStack(spacing: 12) {
                Image(systemName: tip.0).font(.system(size: 18)).foregroundStyle(t.accent).frame(width: 28)
                Text(tip.1).font(.subheadline).foregroundStyle(t.ink).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "arrow.right.circle").foregroundStyle(t.inkSoft)
            }
            .card(t, padding: 14)
        }
        .buttonStyle(PressStyle())
        .accessibilityHint("Next tip")
    }

    private func shuffle() {
        let pool = app.allThemes.filter { $0.id != app.themeID }
        if let pick = pool.randomElement() { Haptics.success(); app.apply(pick) }
    }
}
