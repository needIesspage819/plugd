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
    @State private var objects: [UIImage] = []
    @State private var lifting = false
    @State private var word = ""
    @State private var wordFailed = false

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
                        objectStrip(t)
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
            .navigationTitle("Make a theme")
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
        .onDisappear { if !saved { PhotoBank.delete(names + (1...3).map { Cutouts.ownName(themeID, $0) }); Cutouts.forget(themeID) } }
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
            Text("Make a theme from anything").font(.title2.weight(.bold))
            Text("Type what you love and Plugd finds real photos, or pick your own. You get the wallpaper, widgets, icons and a floating object.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            wordBox
            Text("or").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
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
            // Real iPhone proportions, with room under the phone for the page dots.
            PhoneFrame(corner: 28) { HomeScreenMock(theme: t) }
                .aspectRatio(393.0 / 852.0, contentMode: .fit).padding(.bottom, 30).tag(0)
            PhoneFrame(corner: 28) { ZStack { ThemeArt(theme: t); LockScreenMock(theme: t) } }
                .aspectRatio(393.0 / 852.0, contentMode: .fit).padding(.bottom, 30).tag(1)
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .frame(height: 450)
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

    /// Type anything ("Spider-Man", "money", "Tokyo at night") and get a whole theme from real photos.
    private var wordBox: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "sparkle.magnifyingglass").foregroundStyle(.secondary)
                TextField("Type anything: Spider-Man, money, Tokyo", text: $word)
                    .submitLabel(.go).onSubmit { Task { await makeFromWord() } }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.07)))
            Button { Task { await makeFromWord() } } label: {
                Label("Make my theme", systemImage: "wand.and.stars")
                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(Capsule().fill(Color.accentColor)).foregroundStyle(.white)
            }
            .disabled(word.trimmingCharacters(in: .whitespaces).isEmpty || loading)
            if wordFailed {
                Text("Couldn't find photos for that. Try other words.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func objectStrip(_ t: PlugdTheme) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("FLOATING OBJECT").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                if lifting { ProgressView().controlSize(.small) }
                Spacer()
            }
            if objects.isEmpty && !lifting {
                Text("No clear subject in these photos. Widgets use the photos instead.").font(.caption).foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(objects.enumerated()), id: \.offset) { i, o in
                            Button { pickObject(i) } label: {
                                Image(uiImage: o).resizable().scaledToFit().padding(8)
                                    .frame(width: 80, height: 80)
                                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.07)))
                                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(i == 0 ? t.accent : .clear, lineWidth: 3))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
                Text("Lifted out of your photos. It floats on the Lock Screen, charging screen and Object Studio. Tap to pick.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Work

    private func makeFromWord() async {
        let term = word.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return }
        loading = true; wordFailed = false
        defer { loading = false }
        guard let found = await OnlinePhotoSearch.find(term, count: 12), !found.isEmpty else { wordFailed = true; return }
        var imgs: [UIImage] = []
        await withTaskGroup(of: (Int, UIImage?).self) { g in
            for (i, p) in found.prefix(8).enumerated() { g.addTask { (i, await OnlinePhotoSearch.image(p)) } }
            var got: [(Int, UIImage)] = []
            for await (i, img) in g { if let img { got.append((i, img)) } }
            imgs = got.sorted { $0.0 < $1.0 }.prefix(6).map { $0.1 }
        }
        guard !imgs.isEmpty else { wordFailed = true; return }
        name = term.capitalized
        iconStyle = .photo
        store(imgs)
    }

    /// Lifts the main subject out of each photo; the clearest three become the theme's floating objects.
    private func liftObjects(_ imgs: [UIImage]) async {
        lifting = true
        defer { lifting = false }
        var found: [UIImage] = []
        for img in imgs.prefix(6) {
            guard let cut = await SubjectLift.lift(img) else { continue }
            // Skip slivers and near-full-frame "subjects" (Vision sometimes takes the whole picture).
            let cover = (cut.size.width * cut.size.height) / max(1, img.size.width * img.size.height)
            if cover > 0.02 && cover < 0.85 { found.append(cut) }
            if found.count == 3 { break }
        }
        objects = found
        saveObjects()
    }

    private func saveObjects() {
        PhotoBank.delete((1...3).map { Cutouts.ownName(themeID, $0) })
        for (i, o) in objects.prefix(3).enumerated() { _ = PhotoBank.savePNG(o, name: Cutouts.ownName(themeID, i + 1)) }
        Cutouts.forget(themeID)
    }

    private func pickObject(_ i: Int) {
        guard i > 0, i < objects.count else { return }
        Haptics.select()
        withAnimation(.smooth) { objects.insert(objects.remove(at: i), at: 0) }
        saveObjects()
    }

    private func load(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        loading = true
        var imgs: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self), let img = PhotoBank.thumbnail(data, maxSide: 1600) {
                imgs.append(img)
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
        Task { await liftObjects(imgs) }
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
                    Text("Theme from anything").font(.system(.headline, design: theme.fontDesign)).foregroundStyle(theme.ink)
                    Text("Type a word or pick pics. Real photos become the whole theme.").font(.caption).foregroundStyle(theme.inkSoft).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(theme.inkSoft)
            }
            .card(theme, padding: 14)
        }
        .buttonStyle(PressStyle())
    }
}
