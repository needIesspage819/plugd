import SwiftUI
import PhotosUI

/// Turns a few of your own pictures into a full theme, in three big steps like the welcome screens:
/// frame the wallpaper at the phone's real shape, check the colors and icon look, pick the floating object.
struct PhotoThemeMaker: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    enum Step: Int, CaseIterable {
        case frame, look, object
        var title: String {
            switch self {
            case .frame: return "Frame your wallpaper"
            case .look: return "Colors and icons"
            case .object: return "Your floating object"
            }
        }
    }

    @State private var picks: [PhotosPickerItem] = []
    /// Saved files: [0] is the framed wallpaper, the rest feed widgets and photo icons.
    @State private var names: [String] = []
    /// The photos as picked (uncropped), same order as `names`.
    @State private var images: [UIImage] = []
    @State private var name = "My Photos"
    @State private var iconStyle: IconStyle = .photo
    /// Set once you choose a look yourself, so the suggestion stops changing it.
    @State private var iconPicked = false
    /// nil = let the photo decide light or dark.
    @State private var darkChoice: Bool? = nil
    @State private var stats: PhotoPalette.Stats? = nil
    @State private var step: Step = .frame
    @State private var lockPage = false
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var rev = 0
    @State private var loading = false
    @State private var saved = false
    @State private var applyAll = false
    @State private var showOnline = false
    @State private var themeID = "photo-" + UUID().uuidString.prefix(8).lowercased()
    @State private var objects: [UIImage] = []
    @State private var lifting = false
    @State private var word = ""
    @State private var wordFailed = false

    private let looks: [IconStyle] = [.photo, .real3D, .glass, .neon, .gradient, .soft, .sticker, .comic, .mono]

    /// Width / height of this phone's screen, so the wallpaper is framed exactly as it will show.
    @MainActor static var phoneAspect: CGFloat {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let s: CGSize = scene?.screen.bounds.size ?? CGSize(width: 393, height: 852)
        let short = min(s.width, s.height), long = max(s.width, s.height)
        return long > 0 ? short / long : 393.0 / 852.0
    }

    private var aspect: CGFloat { Self.phoneAspect }
    private var dark: Bool { darkChoice ?? !(stats?.prefersLight ?? false) }
    private var suggested: IconStyle? {
        stats.map { PhotoPalette.suggestedIcon($0, dark: dark, photos: images.count) }
    }

    private var draft: PlugdTheme? {
        guard !names.isEmpty, let st = stats else { return nil }
        return Self.theme(id: themeID, name: name, names: names, icon: iconStyle, stats: st, dark: dark)
    }

    static func theme(id: String, name: String, names: [String], icon: IconStyle, stats: PhotoPalette.Stats, dark: Bool) -> PlugdTheme {
        let c = PhotoPalette.colors(stats, dark: dark)
        let n = name.trimmingCharacters(in: .whitespaces)
        return PlugdTheme(id: id, name: n.isEmpty ? "My Photos" : n,
                          vibe: "Made from my photos", palette: c.palette, accentHex: c.accent, glyphHex: c.glyph,
                          iconStyle: icon, wallStyle: .mesh, chargeStyle: .liquid, font: .rounded, isDark: dark,
                          tags: ["Mine", "Photo"], isCustom: true, live: .fireflies, photos: names)
    }

    static func make(id: String, name: String, images: [UIImage], names: [String], icon: IconStyle) -> PlugdTheme {
        let st = PhotoPalette.stats(wall: images.first, others: Array(images.dropFirst()))
        return theme(id: id, name: name, names: names, icon: icon, stats: st, dark: !st.prefersLight)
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
        let t = draft
        ZStack {
            backdrop(t)
            if let t {
                editor(t)
            } else {
                start
            }
            if loading {
                ProgressView().controlSize(.large).tint(.white)
                    .padding(30).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
            }
        }
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
        // Dragging the wallpaper shouldn't swipe the sheet away and lose the work.
        .interactiveDismissDisabled(!names.isEmpty)
        .onChange(of: picks) { _, items in Task { await load(items) } }
        .onChange(of: darkChoice) { _, _ in suggestLook() }
        .onDisappear { if !saved { PhotoBank.delete(names + (1...3).map { Cutouts.ownName(themeID, $0) }); Cutouts.forget(themeID) } }
        .sheet(isPresented: $applyAll, onDismiss: { dismiss() }) {
            if let t = app.customThemes.first(where: { $0.id == themeID }) { ApplyAllSheet(theme: t).environmentObject(app) }
        }
        .task { if Snapshot.screen == "photo-maker" { await loadDemo() } }
        .sheet(isPresented: $showOnline) { OnlinePhotosView { imgs in store(imgs) } }
    }

    // MARK: Screens

    /// Full-bleed art behind everything, like the welcome screens: your theme once there is one.
    @ViewBuilder private func backdrop(_ t: PlugdTheme?) -> some View {
        let shown = t ?? ThemeLibrary.theme(id: app.themeID, custom: app.customThemes)
        let blur: CGFloat = t == nil ? 0 : 36
        ThemeArt(theme: shown).blur(radius: blur).ignoresSafeArea()
            .animation(.smooth(duration: 0.6), value: shown)
        LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.1), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }

    private func topBar(_ t: PlugdTheme?) -> some View {
        HStack {
            if t != nil && step != .frame {
                Button { back() } label: { Label("Back", systemImage: "chevron.left") }
            } else {
                Button("Cancel") { dismiss() }
            }
            Spacer()
            if let t {
                Button("Save") { save(t); dismiss() }.fontWeight(.bold)
            }
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 22)
        .padding(.top, 16)
    }

    private var start: some View {
        VStack(spacing: 16) {
            topBar(nil)
            Spacer()
            Text("Make a theme from anything")
                .font(.system(size: 32, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text("Type what you love or pick your photos. You get the wallpaper, colors, icons and a floating object.")
                .font(.body).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                .padding(.horizontal, 6)
            wordBox.padding(.top, 6)
            HStack(spacing: 10) {
                PhotosPicker(selection: $picks, maxSelectionCount: 6, matching: .images) {
                    Label("My photos", systemImage: "photo.stack.fill")
                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 15)
                        .background(Capsule().fill(.white.opacity(0.16))).foregroundStyle(.white)
                }
                Button { showOnline = true } label: {
                    Label("Online", systemImage: "globe")
                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 15)
                        .background(Capsule().fill(.white.opacity(0.16))).foregroundStyle(.white)
                }
            }
            Text("Your own photos stay on this phone.").font(.caption).foregroundStyle(.white.opacity(0.7))
            Spacer().frame(height: 14)
        }
        .padding(.horizontal, 24)
    }

    private func editor(_ t: PlugdTheme) -> some View {
        VStack(spacing: 14) {
            topBar(t)
            stage(t)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 28)
            VStack(spacing: 14) {
                Text(step.title)
                    .font(.system(size: 26, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    .id(step)
                    .transition(.opacity)
                controls(t)
                HStack(spacing: 8) {
                    ForEach(Step.allCases, id: \.self) { s in
                        Capsule().fill(.white.opacity(s == step ? 1 : 0.35)).frame(width: s == step ? 22 : 8, height: 8)
                    }
                }
                .animation(.snappy, value: step)
                Button { next(t) } label: {
                    Text(step == .object ? "Save and put on my phone" : "Next").frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle(theme: t.forcedDark))
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 14)
        }
    }

    /// The big preview for each step.
    @ViewBuilder private func stage(_ t: PlugdTheme) -> some View {
        switch step {
        case .frame:
            if let img = images.first {
                WallCropper(image: img, aspect: aspect, theme: t, zoom: $zoom, pan: $pan) { writeWall() }
                    .aspectRatio(aspect, contentMode: .fit)
            }
        case .look:
            TabView(selection: $lockPage) {
                phone { HomeScreenMock(theme: t) }.padding(.bottom, 30).tag(false)
                phone { ZStack { ThemeArt(theme: t); LockScreenMock(theme: t) } }.padding(.bottom, 30).tag(true)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
        case .object:
            phone {
                if objects.isEmpty {
                    ZStack { ThemeArt(theme: t); LockScreenMock(theme: t) }
                } else {
                    ThemeArt(theme: t, variant: ThemeArt.objectDepthPreview)
                }
            }
        }
    }

    /// A phone at this phone's real shape, sized to fit.
    private func phone<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        let c = content()
        return GeometryReader { g in
            PhoneFrame(corner: g.size.width * 0.14) { c }
        }
        .aspectRatio(aspect, contentMode: .fit)
    }

    @ViewBuilder private func controls(_ t: PlugdTheme) -> some View {
        switch step {
        case .frame: photoStrip(t)
        case .look:
            VStack(spacing: 12) {
                modeRow(t)
                looksRow(t)
            }
        case .object:
            VStack(spacing: 12) {
                objectStrip(t)
                TextField("Name", text: $name)
                    .font(.headline).foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(12)
                    .background(Capsule().fill(.white.opacity(0.14)))
            }
        }
    }

    // MARK: Controls

    private func photoStrip(_ t: PlugdTheme) -> some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(images.enumerated()), id: \.offset) { i, img in
                        Button { makeWallpaper(i) } label: {
                            Image(uiImage: img).resizable().scaledToFill()
                                .frame(width: 54, height: 74).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(i == 0 ? Color.white : .clear, lineWidth: 2.5))
                        }
                        .buttonStyle(PressStyle())
                    }
                    PhotosPicker(selection: $picks, maxSelectionCount: 6, matching: .images) {
                        addTile("photo.badge.plus")
                    }
                    Button { showOnline = true } label: { addTile("globe") }.buttonStyle(PressStyle())
                }
                .padding(.horizontal, 2)
            }
            Text("Pinch and drag to frame it. Tap a photo to use it instead.")
                .font(.caption).foregroundStyle(.white.opacity(0.7))
        }
    }

    private func addTile(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
            .frame(width: 54, height: 74)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.14)))
    }

    private func modeRow(_ t: PlugdTheme) -> some View {
        HStack(spacing: 8) {
            ForEach([true, false], id: \.self) { d in
                Button {
                    Haptics.select()
                    withAnimation(.smooth) { darkChoice = d }
                } label: {
                    Label(d ? "Dark" : "Light", systemImage: d ? "moon.fill" : "sun.max.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        .background(Capsule().fill(t.isDark == d ? Color.white : Color.white.opacity(0.14)))
                        .foregroundStyle(t.isDark == d ? Color.black : Color.white)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            HStack(spacing: -6) {
                ForEach(0..<t.palette.count, id: \.self) { i in
                    Circle().fill(Color(hex: t.palette[i])).frame(width: 24, height: 24)
                        .overlay(Circle().strokeBorder(.white.opacity(0.8), lineWidth: 1.5))
                }
            }
        }
    }

    private func looksRow(_ t: PlugdTheme) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(looks) { s in
                    Button {
                        Haptics.select()
                        iconPicked = true
                        iconStyle = s
                    } label: {
                        VStack(spacing: 6) {
                            ThemedIcon(app: AppCatalog.all[0], theme: t, style: s, size: 50)
                                .overlay(RoundedRectangle(cornerRadius: 50 * 0.225, style: .continuous)
                                    .strokeBorder(iconStyle == s ? Color.white : .clear, lineWidth: 2.5).padding(-4))
                                .overlay(alignment: .topTrailing) {
                                    if s == suggested {
                                        Image(systemName: "sparkles").font(.system(size: 10, weight: .bold)).foregroundStyle(.black)
                                            .padding(4).background(Circle().fill(.white)).offset(x: 8, y: -8)
                                    }
                                }
                            Text(s.label).font(.caption2.weight(.semibold))
                                .foregroundStyle(.white.opacity(iconStyle == s ? 1 : 0.7))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 10).padding(.horizontal, 6)
        }
    }

    private func objectStrip(_ t: PlugdTheme) -> some View {
        Group {
            if lifting && objects.isEmpty {
                HStack(spacing: 8) {
                    ProgressView().tint(.white)
                    Text("Lifting the subject out of your photos").font(.subheadline).foregroundStyle(.white.opacity(0.8))
                }
                .frame(height: 76)
            } else if objects.isEmpty {
                Text("No clear subject in these photos, so widgets use the photos instead.")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.75)).multilineTextAlignment(.center)
                    .frame(minHeight: 50)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(objects.enumerated()), id: \.offset) { i, o in
                            Button { pickObject(i) } label: {
                                Image(uiImage: o).resizable().scaledToFit().padding(8)
                                    .frame(width: 76, height: 76)
                                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.12)))
                                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(i == 0 ? Color.white : .clear, lineWidth: 2.5))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    .padding(2)
                }
            }
        }
    }

    /// Type anything ("Spider-Man", "money", "Tokyo at night") and get a whole theme from real photos.
    private var wordBox: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "sparkle.magnifyingglass").foregroundStyle(.white.opacity(0.7))
                TextField("Type anything: Spider-Man, money, Tokyo", text: $word)
                    .foregroundStyle(.white)
                    .submitLabel(.go).onSubmit { Task { await makeFromWord() } }
            }
            .padding(15)
            .background(Capsule().fill(.white.opacity(0.16)))
            Button { Task { await makeFromWord() } } label: {
                Label("Make my theme", systemImage: "wand.and.stars").frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle(theme: ThemeLibrary.theme(id: app.themeID, custom: app.customThemes).forcedDark, big: true))
            .disabled(word.trimmingCharacters(in: .whitespaces).isEmpty || loading)
            if wordFailed {
                Text("Couldn't find photos for that. Try other words.").font(.caption).foregroundStyle(.white.opacity(0.8))
            }
        }
    }

    // MARK: Work

    private func next(_ t: PlugdTheme) {
        Haptics.tap()
        if let s = Step(rawValue: step.rawValue + 1) {
            withAnimation(.smooth) { step = s }
        } else {
            save(t); applyAll = true
        }
    }

    private func back() {
        Haptics.tap()
        withAnimation(.smooth) { step = Step(rawValue: step.rawValue - 1) ?? .frame }
    }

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
        store(imgs)
    }

    /// Lifts the main subject out of each photo (Vision); the clearest three become the theme's floating objects.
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
            // Decoded straight to phone size: never the full camera bitmap.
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
        rev += 1
        // Slot 0 (the framed wallpaper) is written by writeWall; keep only photos that saved, so slots line up.
        var kept: [UIImage] = [imgs[0]]
        var out: [String] = []
        for (i, img) in imgs.enumerated() where i > 0 {
            if let n = PhotoBank.save(img, name: "\(themeID)-\(rev)-\(i).jpg") { kept.append(img); out.append(n) }
        }
        zoom = 1; pan = .zero; darkChoice = nil; iconPicked = false; objects = []
        withAnimation(.smooth) {
            step = .frame
            images = kept
            names = out
        }
        writeWall(fresh: true)
        Haptics.success()
        Task { await liftObjects(kept) }
    }

    /// Crops the wallpaper photo to the phone's shape as framed and saves it as slot 0, then re-reads its colors.
    private func writeWall(fresh: Bool = false) {
        guard let img = images.first else { return }
        let cut = PhotoCrop.crop(img, aspect: aspect, zoom: zoom, pan: pan)
        rev += 1
        // A new file name each time: PhotoBank caches images by name.
        guard let n = PhotoBank.save(cut, name: "\(themeID)-wall-\(rev).jpg") else {
            if fresh { images.removeFirst() }
            return
        }
        if fresh || names.isEmpty {
            names.insert(n, at: 0)
        } else {
            PhotoBank.delete([names[0]])
            names[0] = n
        }
        stats = PhotoPalette.stats(wall: cut, others: Array(images.dropFirst()))
        suggestLook()
    }

    private func suggestLook() {
        guard !iconPicked, let s = suggested else { return }
        iconStyle = s
    }

    private func makeWallpaper(_ i: Int) {
        guard i > 0, i < images.count, i < names.count else { return }
        Haptics.select()
        rev += 1
        // The old wallpaper goes back to that widget slot, uncropped.
        guard let n = PhotoBank.save(images[0], name: "\(themeID)-\(rev)-\(i).jpg") else { return }
        PhotoBank.delete([names[i]])
        names[i] = n
        images.swapAt(0, i)
        zoom = 1; pan = .zero
        writeWall()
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

/// The wallpaper inside a phone at its real shape: drag to move, pinch to zoom, double-tap to reset.
/// The Lock Screen clock sits on top so you can keep faces clear of it.
private struct WallCropper: View {
    let image: UIImage
    let aspect: CGFloat
    let theme: PlugdTheme
    @Binding var zoom: CGFloat
    @Binding var pan: CGSize
    let onCommit: () -> Void
    @GestureState private var drag: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1

    private var pixels: CGSize {
        guard let cg = image.cgImage else { return image.size }
        return CGSize(width: cg.width, height: cg.height)
    }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let z = PhotoCrop.clampZoom(zoom * pinch)
            let raw = CGSize(width: pan.width + drag.width / max(w, 1), height: pan.height + drag.height / max(h, 1))
            let p = PhotoCrop.clampPan(raw, pixel: pixels, aspect: aspect, zoom: z)
            PhoneFrame(corner: w * 0.14) {
                ZStack {
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: w, height: h)
                        .scaleEffect(z)
                        .offset(x: p.width * w, y: p.height * h)
                        .frame(width: w, height: h)
                        .clipped()
                    LockScreenMock(theme: theme, showActivity: false).opacity(0.9).allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .updating($drag) { v, s, _ in s = v.translation }
                    .onEnded { v in
                        let moved = CGSize(width: pan.width + v.translation.width / max(w, 1), height: pan.height + v.translation.height / max(h, 1))
                        pan = PhotoCrop.clampPan(moved, pixel: pixels, aspect: aspect, zoom: zoom)
                        onCommit()
                    }
            )
            .simultaneousGesture(
                MagnifyGesture()
                    .updating($pinch) { v, s, _ in s = v.magnification }
                    .onEnded { v in
                        zoom = PhotoCrop.clampZoom(zoom * v.magnification)
                        pan = PhotoCrop.clampPan(pan, pixel: pixels, aspect: aspect, zoom: zoom)
                        onCommit()
                    }
            )
            .onTapGesture(count: 2) {
                Haptics.tap()
                withAnimation(.smooth) { zoom = 1; pan = .zero }
                onCommit()
            }
        }
    }
}

/// Crop math for the wallpaper framer. `pan` is in fractions of the frame (0.1 = a tenth of its width or height).
enum PhotoCrop {
    static func clampZoom(_ z: CGFloat) -> CGFloat { min(3, max(1, z)) }

    /// Keeps the photo covering the whole frame.
    static func clampPan(_ p: CGSize, pixel: CGSize, aspect a: CGFloat, zoom z: CGFloat) -> CGSize {
        let fit = max(1, min(pixel.width, pixel.height * a))
        let fillW = pixel.width / fit
        let fillH = pixel.height * a / fit
        let mx = max(0, (z * fillW - 1) / 2)
        let my = max(0, (z * fillH - 1) / 2)
        return CGSize(width: min(mx, max(-mx, p.width)), height: min(my, max(-my, p.height)))
    }

    /// The part of the photo (in pixels) that the frame shows.
    static func rect(pixel: CGSize, aspect a: CGFloat, zoom z: CGFloat, pan: CGSize) -> CGRect {
        let cw = min(pixel.width, pixel.height * a) / clampZoom(z)
        let ch = cw / a
        let cx = pixel.width / 2 - pan.width * cw
        let cy = pixel.height / 2 - pan.height * ch
        let r = CGRect(x: cx - cw / 2, y: cy - ch / 2, width: cw, height: ch)
        return r.integral.intersection(CGRect(origin: .zero, size: pixel))
    }

    static func crop(_ img: UIImage, aspect: CGFloat, zoom: CGFloat, pan: CGSize) -> UIImage {
        // Pixel math needs an upright bitmap; redraw anything that carries an orientation flag.
        let up = img.imageOrientation == .up ? img : PhotoBank.downscale(img, maxSide: max(img.size.width, img.size.height))
        guard let cg = up.cgImage else { return img }
        let px = CGSize(width: cg.width, height: cg.height)
        let p = clampPan(pan, pixel: px, aspect: aspect, zoom: zoom)
        guard let out = cg.cropping(to: rect(pixel: px, aspect: aspect, zoom: zoom, pan: p)) else { return up }
        return UIImage(cgImage: out)
    }
}

/// Theme colors from photos: k-means swatches, a light or dark call from the wallpaper's brightness,
/// and accents pushed until they read on the base (3:1 contrast or better).
enum PhotoPalette {
    struct Swatch: Equatable {
        var h: CGFloat
        var s: CGFloat
        var b: CGFloat
        var share: CGFloat
    }

    struct Stats: Equatable {
        var swatches: [Swatch]
        var prefersLight: Bool
        var maxSat: CGFloat
        var meanBright: CGFloat
    }

    static func stats(wall: UIImage?, others: [UIImage]) -> Stats {
        let wallPx: [SIMD3<Float>] = wall.map { pixels($0, side: 32) } ?? []
        var all = wallPx
        for img in others.prefix(5) { all += pixels(img, side: 16) }
        let total = CGFloat(max(1, all.count))
        let sw: [Swatch] = kmeans(all, k: 6).map { c in
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(red: CGFloat(c.center.x), green: CGFloat(c.center.y), blue: CGFloat(c.center.z), alpha: 1)
                .getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            return Swatch(h: h, s: s, b: b, share: CGFloat(c.count) / total)
        }
        let src = wallPx.isEmpty ? all : wallPx
        var luma: Float = 0
        for p in src { luma += 0.299 * p.x + 0.587 * p.y + 0.114 * p.z }
        let mean = CGFloat(luma / Float(max(1, src.count)))
        let maxSat = sw.filter { $0.share > 0.04 }.map(\.s).max() ?? 0
        return Stats(swatches: sw, prefersLight: mean > 0.62, maxSat: maxSat, meanBright: mean)
    }

    /// Base, mid, glow, pop (darkest-or-lightest first, like built-in themes), the accent and the logo glyph color.
    static func colors(_ st: Stats, dark: Bool) -> (palette: [String], accent: String, glyph: String) {
        let sw = st.swatches
        guard let darkest = sw.min(by: { $0.b < $1.b }), let lightest = sw.max(by: { $0.b < $1.b }),
              let common = sw.max(by: { $0.share < $1.share }) else {
            if dark { return (["0E0E14", "23233A", "7A5CFF", "FF5C8A"], "FF5C8A", "FFFFFF") }
            return (["F6F4FA", "E2DDF0", "6A4CE0", "E0306E"], "6A4CE0", "1C1C1C")
        }
        let base = dark ? hex(darkest.h, min(0.55, darkest.s), 0.1) : hex(lightest.h, min(0.1, lightest.s), 0.97)
        let mid = dark ? hex(common.h, min(0.5, common.s), 0.24) : hex(common.h, min(0.28, common.s), 0.86)
        let glyph = dark ? "FFFFFF" : "1C1C1C"
        if st.maxSat < 0.12 {
            // A black-and-white or grey photo: keep the theme neutral too.
            let ink = dark ? "F2F2F2" : "1C1C1C"
            let soft = dark ? "8A8A8A" : "6A6A6A"
            return ([base, mid, soft, ink], ink, glyph)
        }
        let glow = sw.max { score($0) < score($1) } ?? common
        let far = sw.filter { gap($0.h, glow.h) > 0.15 && $0.s > 0.25 }
        let pop = far.max { score($0) < score($1) }
            ?? Swatch(h: (glow.h + 0.5).truncatingRemainder(dividingBy: 1), s: 0.7, b: 0.9, share: 0)
        let accent = readable(glow, on: base, dark: dark)
        return ([base, mid, accent, readable(pop, on: base, dark: dark)], accent, glyph)
    }

    static func suggestedIcon(_ st: Stats, dark: Bool, photos: Int) -> IconStyle {
        if st.maxSat < 0.12 { return .mono }
        if dark && st.meanBright < 0.3 && st.maxSat > 0.6 { return .neon }   // night lights, neon signs
        if !dark { return .soft }
        if photos >= 3 { return .photo }                                    // enough subject photos for icon tiles
        return st.maxSat > 0.45 ? .gradient : .glass
    }

    // MARK: Helpers

    private static func score(_ s: Swatch) -> CGFloat { s.s * (0.35 + s.b) * s.share.squareRoot() }

    private static func gap(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        let d = abs(a - b)
        return min(d, 1 - d)
    }

    /// The swatch made bright (dark themes) or deep (light themes) enough to read on the base.
    private static func readable(_ c: Swatch, on baseHex: String, dark: Bool) -> String {
        let bl = luminance(baseHex)
        var s: CGFloat = min(1, max(0.5, c.s))
        var b: CGFloat = dark ? max(0.85, c.b) : min(0.72, c.b)
        var out = hex(c.h, s, b)
        for _ in 0..<16 {
            if contrast(luminance(out), bl) >= 3 { break }
            if dark {
                if b < 1 { b = min(1, b + 0.05) } else { s = max(0, s - 0.1) }
            } else {
                b = max(0.15, b - 0.05)
            }
            out = hex(c.h, s, b)
        }
        return out
    }

    static func contrast(_ a: CGFloat, _ b: CGFloat) -> CGFloat { (max(a, b) + 0.05) / (min(a, b) + 0.05) }

    /// WCAG relative luminance of a hex color.
    static func luminance(_ hex: String) -> CGFloat {
        guard let v = UInt32(hex, radix: 16) else { return 0 }
        func lin(_ c: UInt32) -> Double {
            let x = Double(c) / 255
            return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
        }
        let y = 0.2126 * lin((v >> 16) & 0xFF) + 0.7152 * lin((v >> 8) & 0xFF) + 0.0722 * lin(v & 0xFF)
        return CGFloat(y)
    }

    static func hex(_ h: CGFloat, _ s: CGFloat, _ b: CGFloat) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0, a: CGFloat = 0
        let c = UIColor(hue: h, saturation: min(1, max(0, s)), brightness: min(1, max(0, b)), alpha: 1)
        c.getRed(&r, green: &g, blue: &bl, alpha: &a)
        func byte(_ v: CGFloat) -> Int { Int(min(255, max(0, (v * 255).rounded()))) }
        return String(format: "%02X%02X%02X", byte(r), byte(g), byte(bl))
    }

    /// The photo squeezed to side x side RGB pixels (0...1).
    private static func pixels(_ img: UIImage, side: Int) -> [SIMD3<Float>] {
        guard let cg = img.cgImage else { return [] }
        var raw = [UInt8](repeating: 0, count: side * side * 4)
        let ok = raw.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard ok else { return [] }
        var out: [SIMD3<Float>] = []
        out.reserveCapacity(side * side)
        for i in stride(from: 0, to: raw.count, by: 4) {
            out.append(SIMD3<Float>(Float(raw[i]) / 255, Float(raw[i + 1]) / 255, Float(raw[i + 2]) / 255))
        }
        return out
    }

    /// Plain k-means on RGB, seeded from brightness quantiles so dark, mid and bright areas each get a center.
    static func kmeans(_ px: [SIMD3<Float>], k: Int) -> [(center: SIMD3<Float>, count: Int)] {
        guard !px.isEmpty, k > 0 else { return [] }
        let sorted = px.sorted { ($0.x + $0.y + $0.z) < ($1.x + $1.y + $1.z) }
        var centers: [SIMD3<Float>] = (0..<k).map { j in sorted[min(sorted.count - 1, (2 * j + 1) * sorted.count / (2 * k))] }
        var counts = [Int](repeating: 0, count: k)
        for _ in 0..<10 {
            var sums = [SIMD3<Float>](repeating: SIMD3<Float>(0, 0, 0), count: k)
            counts = [Int](repeating: 0, count: k)
            for p in px {
                var best = 0
                var bestD = Float.greatestFiniteMagnitude
                for j in 0..<k {
                    let d = p - centers[j]
                    let dist = d.x * d.x + d.y * d.y + d.z * d.z
                    if dist < bestD { bestD = dist; best = j }
                }
                sums[best] += p
                counts[best] += 1
            }
            for j in 0..<k where counts[j] > 0 { centers[j] = sums[j] / Float(counts[j]) }
        }
        return (0..<k).filter { counts[$0] > 0 }.map { (center: centers[$0], count: counts[$0]) }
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
