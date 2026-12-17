import SwiftUI

/// Mix three themes into one of your own: the wallpaper from one, the icons from another, the floating objects from a third.
struct ThemeMixerSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var wallID: String
    @State private var iconID: String
    @State private var objectID: String
    @State private var charge: ChargeStyle
    @State private var name = ""
    @State private var part: Part = .wall

    enum Part: String, CaseIterable, Identifiable {
        case wall = "Wallpaper", icons = "Icons", objects = "Objects"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .wall: "photo"
            case .icons: "square.grid.2x2.fill"
            case .objects: "sparkles"
            }
        }
    }

    init(start: PlugdTheme) {
        let base = ThemeLibrary.gallery.first { $0.id == start.id } ?? ThemeLibrary.gallery.first ?? ThemeLibrary.fallback
        _wallID = State(initialValue: base.id)
        _iconID = State(initialValue: base.id)
        _objectID = State(initialValue: base.id)
        _charge = State(initialValue: base.chargeStyle)
    }

    private var themes: [PlugdTheme] { ThemeLibrary.gallery }
    private var wall: PlugdTheme { ThemeLibrary.theme(id: wallID) }
    private var icons: PlugdTheme { ThemeLibrary.theme(id: iconID) }
    private var objects: PlugdTheme { ThemeLibrary.theme(id: objectID) }

    private var mix: PlugdTheme {
        var t = wall
        t.id = "mix-\(wallID)-\(iconID)-\(objectID)"
        let n = name.trimmingCharacters(in: .whitespaces)
        t.name = n.isEmpty ? autoName : n
        t.vibe = "\(wall.name) wallpaper, \(icons.name) icons, \(objects.name) objects"
        t.isCustom = true
        t.iconsFrom = iconID == wallID ? nil : iconID
        t.objectsFrom = objectID == wallID ? nil : objectID
        t.iconStyle = icons.iconStyle
        t.chargeStyle = charge
        t.tags = ["Mine"]
        return t
    }

    private var autoName: String {
        let a = wall.name.split(separator: " ").first.map { String($0) } ?? wall.name
        let b = icons.name.split(separator: " ").last.map { String($0) } ?? icons.name
        return a == b ? wall.name : "\(a) \(b)"
    }

    private var selectedID: Binding<String> {
        switch part {
        case .wall: $wallID
        case .icons: $iconID
        case .objects: $objectID
        }
    }

    var body: some View {
        let t = mix
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    MixPreview(theme: t).frame(height: 360).padding(.top, 6)

                    HStack(spacing: 8) {
                        ForEach(Part.allCases) { p in
                            Chip(theme: t, label: p.rawValue, symbol: p.symbol, selected: part == p) { withAnimation(.snappy) { part = p } }
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 10) {
                            ForEach(themes) { th in
                                MixTile(theme: th, part: part, selected: selectedID.wrappedValue == th.id) {
                                    Haptics.select()
                                    withAnimation(.snappy) { selectedID.wrappedValue = th.id }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    .frame(height: 132)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Charging screen").font(.headline)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(ChargeStyle.allCases, id: \.self) { c in
                                    Chip(theme: t, label: c.label, symbol: c.symbol, selected: charge == c) { charge = c }
                                }
                            }
                        }
                        Text("Name").font(.headline).padding(.top, 6)
                        TextField(autoName, text: $name)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(t.ink.opacity(0.07)))
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 30)
            }
            .background(ScreenBackground(theme: t))
            .navigationTitle("Mix themes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save + use") {
                        let m = mix
                        app.saveCustomTheme(m)
                        app.apply(m)
                        Haptics.success()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .tint(t.accent)
        .preferredColorScheme(t.scheme)
    }
}

/// A small home screen: the mixed wallpaper, a row of its icons and its floating object.
private struct MixPreview: View {
    let theme: PlugdTheme
    private var apps: [CatalogApp] { Array(IconStore.shared.selectedApps.prefix(12)) }

    var body: some View {
        GeometryReader { g in
            let h = g.size.height, w = h * 9 / 19.5
            ZStack {
                ThemeArt(theme: theme, variant: 0)
                VStack(spacing: 12) {
                    Spacer().frame(height: h * 0.1)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 10) {
                        ForEach(apps) { a in ThemedIcon(app: a, theme: theme, size: w * 0.17) }
                    }
                    .padding(.horizontal, w * 0.08)
                    Spacer()
                    if let obj = Cutouts.trimmed(theme, 1) {
                        Image(uiImage: obj).resizable().scaledToFit()
                            .frame(height: h * 0.24)
                            .shadow(color: .black.opacity(0.45), radius: 10, y: 8)
                            .padding(.bottom, h * 0.06)
                    }
                }
            }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: w * 0.13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: w * 0.13, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 18, y: 10)
            .frame(maxWidth: .infinity)
        }
    }
}

/// One theme to pick, shown as the part you're choosing.
private struct MixTile: View {
    let theme: PlugdTheme
    let part: ThemeMixerSheet.Part
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    switch part {
                    case .wall:
                        ThemeArt(theme: theme, variant: 0)
                    case .icons:
                        ZStack {
                            if let p = theme.widgetPhoto(0) { Image(uiImage: p).resizable().scaledToFill().blur(radius: 6) } else { theme.base }
                            LazyVGrid(columns: [GridItem(.fixed(30)), GridItem(.fixed(30))], spacing: 6) {
                                ForEach(Array(IconStore.shared.selectedApps.prefix(4))) { a in ThemedIcon(app: a, theme: theme, size: 30) }
                            }
                        }
                    case .objects:
                        ZStack {
                            theme.base
                            if let o = Cutouts.trimmed(theme, 1) { Image(uiImage: o).resizable().scaledToFit().padding(8) }
                        }
                    }
                }
                .frame(width: 76, height: 100)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(selected ? theme.accent : .clear, lineWidth: 3))
                Text(theme.name).font(.caption2).lineLimit(1).frame(width: 76)
            }
        }
        .buttonStyle(.plain)
    }
}

/// Entry card on the Themes screen.
struct MixerBanner: View {
    let theme: PlugdTheme
    let action: () -> Void
    private let picks = ["northPole", "tokyoNeon", "goldRush"].map { ThemeLibrary.theme(id: $0) }

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: 14) {
                ZStack {
                    ForEach(0..<3, id: \.self) { i in
                        ThemeArt(theme: picks[i], variant: 0)
                            .frame(width: 34, height: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white.opacity(0.7), lineWidth: 1.5))
                            .rotationEffect(.degrees(Double(i - 1) * 14))
                            .offset(x: CGFloat(i - 1) * 12)
                    }
                }
                .frame(width: 70, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Mix themes").font(.system(.headline, design: theme.fontDesign)).foregroundStyle(theme.ink)
                    Text("Wallpaper from one, icons from another, objects from a third.").font(.caption).foregroundStyle(theme.inkSoft).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(theme.inkSoft)
            }
            .card(theme, padding: 14)
        }
        .buttonStyle(PressStyle())
    }
}
