import SwiftUI
import PhotosUI

/// Turns a few of your own pictures into a full theme:
/// wallpaper, photo widgets, icon tiles cut from the photos, colors pulled from them.
struct PhotoThemeMaker: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var picks: [PhotosPickerItem] = []
    @State private var names: [String] = []
    @State private var images: [UIImage] = []
    @State private var name = "My Photos"
    @State private var iconStyle: IconStyle = .photo
    @State private var loading = false
    @State private var saved = false
    @State private var applyAll = false
    @State private var page = 0
    @State private var showOnline = false
    @State private var themeID = "photo-" + UUID().uuidString.prefix(8).lowercased()

    private let looks: [IconStyle] = [.photo, .real3D, .glass, .neon, .gradient, .sticker, .comic, .mono]

    private var draft: PlugdTheme? {
        guard !names.isEmpty else { return nil }
        return Self.make(id: themeID, name: name, images: images, names: names, icon: iconStyle)
    }

    static func make(id: String, name: String, images: [UIImage], names: [String], icon: IconStyle) -> PlugdTheme {
        let pal = PhotoBank.palette(from: images)
        return PlugdTheme(id: id, name: name.trimmingCharacters(in: .whitespaces).isEmpty ? "My Photos" : name,
                          vibe: "Made from my photos", palette: pal.palette, accentHex: pal.accent, glyphHex: "FFFFFF",
                          iconStyle: icon, wallStyle: .mesh, chargeStyle: .liquid, font: .rounded, isDark: true,
                          tags: ["Mine", "Photo"], isCustom: true, live: .fireflies, photos: names)
    }

    /// Stand-in photos for screenshot runs, which have no camera roll.
    @MainActor static func demoImages() -> [UIImage] {
        ThemeLibrary.gallery.prefix(4).map(\.id).compactMap { id in
            let r = ImageRenderer(content: ThemeArt(theme: ThemeLibrary.theme(id: id), variant: 1).frame(width: 400, height: 860))
            r.scale = 2
            return r.uiImage
        }
    }

    @MainActor static func demoTheme() -> PlugdTheme? {
        let imgs = demoImages()
        let names = imgs.enumerated().compactMap { PhotoBank.save($0.element, name: "photo-demo-\($0.offset).jpg") }
        guard !names.isEmpty else { return nil }
        return make(id: "photo-demo", name: "My Mix", images: imgs, names: names, icon: .photo)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let t = draft {
                        preview(t)
                        photoStrip(t)
                        TextField("Name", text: $name)
                            .font(.title3.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.06)))
                        looksRow(t)
                        Button {
                            save(t); applyAll = true
                        } label: { Label("Save and put on my phone", systemImage: "wand.and.stars") }
                            .buttonStyle(PrimaryButtonStyle(theme: t))
                    } else {
                        empty
                    }
                }
                .padding(20)
            }
            .navigationTitle("Theme from photos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                if let t = draft {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save(t); dismiss() }.fontWeight(.bold)
                    }
                }
            }
            .overlay { if loading { ProgressView().controlSize(.large).padding(30).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20)) } }
        }
        .presentationDragIndicator(.visible)
        .onChange(of: picks) { _, items in Task { await load(items) } }
        .onDisappear { if !saved { PhotoBank.delete(names) } }
        .sheet(isPresented: $applyAll, onDismiss: { dismiss() }) {
            if let t = app.customThemes.first(where: { $0.id == themeID }) { ApplyAllSheet(theme: t).environmentObject(app) }
        }
        .task { if Snapshot.screen == "photo-maker" { await loadDemo() } }
        .sheet(isPresented: $showOnline) { OnlinePhotosView { imgs in store(imgs) } }
    }

    // MARK: Parts

    private var empty: some View {
        VStack(spacing: 16) {
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: [[Color.pink, .orange, .purple][i], [Color.purple, .yellow, .blue][i]], startPoint: .top, endPoint: .bottom))
                        .frame(width: 110, height: 150)
                        .rotationEffect(.degrees(Double(i - 1) * 12))
                        .offset(x: CGFloat(i - 1) * 46)
                        .overlay(Image(systemName: ["person.crop.square", "photo", "sparkles"][i]).font(.title).foregroundStyle(.white).offset(x: CGFloat(i - 1) * 46))
                }
            }
            .frame(height: 190)
            Text("Make a theme from your pics").font(.title2.weight(.bold))
            Text("Pick 1 to 6 photos: a character, a game, your pet, anything. The first becomes the wallpaper, the rest fill widgets, and every icon gets a slice.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            PhotosPicker(selection: $picks, maxSelectionCount: 6, matching: .images) {
                Label("Pick photos", systemImage: "photo.stack.fill")
                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(Capsule().fill(Color.accentColor)).foregroundStyle(.white)
            }
            Button { showOnline = true } label: {
                Label("Find photos online", systemImage: "globe")
                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(Capsule().fill(Color.primary.opacity(0.08))).foregroundStyle(.primary)
            }
            Text("Your own photos stay on this phone.").font(.caption).foregroundStyle(.secondary)
        }
        .padding(.top, 20)
    }

    private func preview(_ t: PlugdTheme) -> some View {
        TabView(selection: $page) {
            PhoneFrame(corner: 30) { HomeScreenMock(theme: t) }.padding(.horizontal, 70).tag(0)
            PhoneFrame(corner: 30) { ZStack { ThemeArt(theme: t); LockScreenMock(theme: t) } }.padding(.horizontal, 70).tag(1)
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .frame(height: 430)
        .animation(.smooth, value: t)
    }

    private func photoStrip(_ t: PlugdTheme) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("YOUR PHOTOS").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                Spacer()
                Button("Online") { showOnline = true }.font(.subheadline.weight(.semibold))
                PhotosPicker(selection: $picks, maxSelectionCount: 6, matching: .images) {
                    Text("Change").font(.subheadline.weight(.semibold))
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(images.enumerated()), id: \.offset) { i, img in
                        Button { makeWallpaper(i) } label: {
                            Image(uiImage: img).resizable().scaledToFill()
                                .frame(width: 70, height: 96).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(alignment: .bottom) {
                                    Text(i == 0 ? "Wallpaper" : i <= 2 ? "Widget" : "Icons")
                                        .font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                                        .padding(.horizontal, 6).padding(.vertical, 3)
                                        .background(Capsule().fill(i == 0 ? t.accent : Color.black.opacity(0.55)))
                                        .padding(5)
                                }
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            Text("Tap a photo to make it the wallpaper.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func looksRow(_ t: PlugdTheme) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ICON LOOK").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(looks) { s in
                        Button { Haptics.select(); iconStyle = s } label: {
                            VStack(spacing: 6) {
                                ThemedIcon(app: AppCatalog.all[0], theme: t, style: s, size: 54)
                                    .overlay(RoundedRectangle(cornerRadius: 54 * 0.225, style: .continuous)
                                        .strokeBorder(iconStyle == s ? t.accent : .clear, lineWidth: 3).padding(-4))
                                Text(s.label).font(.caption2.weight(.semibold)).foregroundStyle(iconStyle == s ? .primary : .secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
            }
        }
    }

    // MARK: Work

    private func load(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        loading = true
        var imgs: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                imgs.append(PhotoBank.downscale(img, maxSide: 1600))
            }
        }
        store(imgs)
        loading = false
    }

    private func store(_ imgs: [UIImage]) {
        guard !imgs.isEmpty else { return }
        PhotoBank.delete(names)
        let stamp = Int(Date().timeIntervalSince1970) % 100_000
        var out: [String] = []
        for (i, img) in imgs.enumerated() {
            if let n = PhotoBank.save(img, name: "\(themeID)-\(stamp)-\(i).jpg") { out.append(n) }
        }
        withAnimation(.smooth) {
            images = imgs
            names = out
        }
        Haptics.success()
    }

    private func makeWallpaper(_ i: Int) {
        guard i > 0, i < names.count else { return }
        Haptics.select()
        withAnimation(.smooth) {
            names.insert(names.remove(at: i), at: 0)
            images.insert(images.remove(at: i), at: 0)
        }
    }

    private func save(_ t: PlugdTheme) {
        saved = true
        Haptics.success()
        app.saveCustomTheme(t)
        app.apply(t)
    }

    /// Screenshot runs have no photos, so use rendered art as stand-ins.
    private func loadDemo() async {
        name = "My Mix"
        store(Self.demoImages())
    }
}

/// Banner that opens the photo maker. Used on Home and Themes.
struct PhotoThemeBanner: View {
    let theme: PlugdTheme
    let action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: 14) {
                ZStack {
                    ForEach(0..<3, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(LinearGradient(colors: [[theme.c2, theme.accent, theme.c3][i], theme.c1], startPoint: .top, endPoint: .bottom))
                            .frame(width: 34, height: 46)
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white.opacity(0.7), lineWidth: 1.5))
                            .rotationEffect(.degrees(Double(i - 1) * 14))
                            .offset(x: CGFloat(i - 1) * 12)
                    }
                    Image(systemName: "plus").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                }
                .frame(width: 70, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Theme from your photos").font(.system(.headline, design: theme.fontDesign)).foregroundStyle(theme.ink)
                    Text("Your pics become the wallpaper, widgets and icons.").font(.caption).foregroundStyle(theme.inkSoft).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(theme.inkSoft)
            }
            .card(theme, padding: 14)
        }
        .buttonStyle(PressStyle())
    }
}
