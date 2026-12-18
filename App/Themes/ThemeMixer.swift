import SwiftUI

/// Mix three themes into one of your own: the wallpaper from one, the icons from another, the floating objects from a third.
struct ThemeMixerSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var wallID: String
    @State private var iconID: String
    @State private var objectID: String
    @State private var charge: ChargeStyle
    @State private var name = ""
    @State private var part: Part = .wall

    enum Part: String, CaseIterable, Identifiable {
        case wall = "Wallpaper", icons = "Icons", objects = "Objects", charge = "Charging"
        var id: String { rawValue }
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
        // Always point at the source themes: the mix has its own id, so bundled icon and object art keyed by theme id
        // would otherwise go missing even when they come from the wallpaper's own theme.
        t.iconsFrom = iconID
        t.objectsFrom = objectID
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
        case .objects, .charge: $objectID
        }
    }

    var body: some View {
        let t = mix
        ZStack {
            RadialGradient(colors: [t.c2.opacity(0.48), t.c0.opacity(0.20), .clear], center: .top, startRadius: 18, endRadius: 430)
                .background(Color.black)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                HStack {
                    Button("Cancel") { dismiss() }
                    Spacer()
                    Button("Save + use") {
                        let m = mix
                        app.saveCustomTheme(m)
                        app.apply(m)
                        Haptics.success()
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .padding(.top, 16)

                MixPreview(theme: t, part: part)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 40)

                TextField(autoName, text: $name)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .submitLabel(.done)

                Group {
                    if typeSize.isAccessibilitySize {
                        partPicker.pickerStyle(.menu)
                    } else {
                        partPicker.pickerStyle(.segmented)
                    }
                }
                .padding(.horizontal, 16)
                .onChange(of: part) { _, _ in Haptics.select() }

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 10) {
                        if part == .charge {
                            ForEach(ChargeStyle.allCases, id: \.self) { c in
                                ChargeTile(style: c, selected: charge == c) {
                                    Haptics.select()
                                    withAnimation(.snappy) { charge = c }
                                }
                            }
                        } else {
                            ForEach(themes) { th in
                                MixTile(theme: th, part: part, selected: selectedID.wrappedValue == th.id) {
                                    Haptics.select()
                                    withAnimation(.snappy) { selectedID.wrappedValue = th.id }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .frame(height: 124)
                .padding(.bottom, 10)
            }
        }
        .tint(t.accent)
        .preferredColorScheme(.dark)
    }

    private var partPicker: some View {
        Picker("Theme component", selection: $part) {
            ForEach(Part.allCases) { p in
                Text(p.rawValue).tag(p)
            }
        }
    }
}

/// Show the result of editing the current component, without applying the draft.
private struct MixPreview: View {
    let theme: PlugdTheme
    let part: ThemeMixerSheet.Part

    var body: some View {
        GeometryReader { g in
            PhoneFrame(corner: g.size.width * 0.14) {
                switch part {
                case .wall:
                    MixerPoster(theme: theme, maxPixel: 1024)
                case .icons:
                    HomeScreenMock(theme: theme)
                case .objects:
                    ThemeArt(theme: theme, variant: Cutouts.image(theme, 1) != nil ? ThemeArt.objectDepthPreview : 0)
                case .charge:
                    ZStack {
                        Color.black
                        MixerPoster(theme: theme, maxPixel: 640).opacity(0.22)
                        ChargeAnimation(style: theme.chargeStyle, theme: theme.forcedDark, level: 0.64, compact: true)
                            .padding(.horizontal, g.size.width * 0.15)
                            .padding(.vertical, g.size.height * 0.23)
                    }
                }
            }
        }
        .aspectRatio(393.0 / 852.0, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(part == .charge ? "Charging preview: \(theme.chargeStyle.label)" : "\(part.rawValue) preview")
    }
}

/// The picker only needs a bounded bitmap, not a second live Home Screen.
private struct MixerPoster: View {
    let theme: PlugdTheme
    let maxPixel: CGFloat

    var body: some View {
        GeometryReader { g in
            if let photo = theme.wallPhoto(0, maxPixel: maxPixel) {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: g.size.width, height: g.size.height)
                    .clipped()
            } else {
                LinearGradient(colors: [theme.c0, theme.c1, theme.c2], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }
}

/// One charging screen style to pick.
private struct ChargeTile: View {
    let style: ChargeStyle
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: style.symbol)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(selected ? Color.black : Color.white)
                    .frame(width: 76, height: 100)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(selected ? Color.white : Color.white.opacity(0.14)))
                Text(style.label).font(.caption2.weight(.semibold)).foregroundStyle(.white).lineLimit(1).frame(width: 76)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
                        MixerPoster(theme: theme, maxPixel: 320)
                    case .icons:
                        ZStack {
                            if let p = theme.widgetPhoto(0) { Image(uiImage: p).resizable().scaledToFill().blur(radius: 6) } else { theme.base }
                            LazyVGrid(columns: [GridItem(.fixed(30)), GridItem(.fixed(30))], spacing: 6) {
                                ForEach(Array(IconStore.shared.selectedApps.prefix(4))) { a in ThemedIcon(app: a, theme: theme, size: 30) }
                            }
                        }
                    case .objects, .charge:
                        ZStack {
                            theme.base
                            if let o = Cutouts.trimmed(theme, 1) { Image(uiImage: o).resizable().scaledToFit().padding(8) }
                        }
                    }
                }
                .frame(width: 76, height: 100)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(selected ? Color.white : .clear, lineWidth: 3))
                Text(theme.name).font(.caption2.weight(.semibold)).foregroundStyle(.white).lineLimit(1).frame(width: 76)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
