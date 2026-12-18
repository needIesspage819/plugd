import SwiftUI
import UIKit
import PhotosUI
import Photos
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins

/// Lifts the main subject out of any photo (like a long-press in Photos) and adds a sticker edge.
enum SubjectLift {
    /// The subject cut out and cropped to its edges, or nil when Vision finds nothing.
    static func lift(_ image: UIImage) async -> UIImage? {
        let upright = PhotoBank.downscale(image, maxSide: 2000)
        guard let cg = upright.cgImage else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> UIImage? in
            let req = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            do {
                try handler.perform([req])
                guard let r = req.results?.first, !r.allInstances.isEmpty else { return nil }
                let buf = try r.generateMaskedImage(ofInstances: r.allInstances, from: handler, croppedToInstancesExtent: true)
                let ci = CIImage(cvPixelBuffer: buf)
                guard let out = CIContext().createCGImage(ci, from: ci.extent) else { return nil }
                return UIImage(cgImage: out)
            } catch {
                return nil
            }
        }.value
    }

    /// The subject at full frame (same size as the photo, clear elsewhere), where it sits (unit point) and how
    /// much of the frame it covers. Used by the depth live screen, so particles can pass behind the subject.
    static func liftFull(_ image: UIImage) async -> (image: UIImage, anchor: UnitPoint, cover: Double)? {
        let upright = PhotoBank.downscale(image, maxSide: 1600)
        guard let cg = upright.cgImage else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> (image: UIImage, anchor: UnitPoint, cover: Double)? in
            let req = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            do {
                try handler.perform([req])
                guard let r = req.results?.first, !r.allInstances.isEmpty else { return nil }
                let buf = try r.generateMaskedImage(ofInstances: r.allInstances, from: handler, croppedToInstancesExtent: false)
                let ci = CIImage(cvPixelBuffer: buf)
                guard let out = CIContext().createCGImage(ci, from: ci.extent) else { return nil }
                // Where the subject is: scan a 48 x 48 copy of its alpha.
                let n = 48
                var px = [UInt8](repeating: 0, count: n * n)
                let drawn = px.withUnsafeMutableBytes { raw -> Bool in
                    guard let ctx = CGContext(data: raw.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
                    ctx.draw(out, in: CGRect(x: 0, y: 0, width: n, height: n))
                    return true
                }
                guard drawn else { return nil }
                var sx = 0.0, sy = 0.0, cnt = 0.0
                for y in 0..<n { for x in 0..<n where px[y * n + x] > 127 { sx += Double(x); sy += Double(y); cnt += 1 } }
                guard cnt > 0 else { return nil }
                let anchor = UnitPoint(x: (sx / cnt + 0.5) / Double(n), y: (sy / cnt + 0.5) / Double(n))
                return (UIImage(cgImage: out), anchor, cnt / Double(n * n))
            } catch {
                return nil
            }
        }.value
    }

    /// Adds a solid edge around the cut-out, like a die-cut sticker.
    static func outlined(_ image: UIImage, width: CGFloat, color: UIColor) -> UIImage {
        guard width > 0 else { return image }
        let pad = width * 2
        let size = CGSize(width: image.size.width + pad * 2, height: image.size.height + pad * 2)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let padded = UIGraphicsImageRenderer(size: size, format: f).image { _ in
            image.draw(in: CGRect(x: pad, y: pad, width: image.size.width, height: image.size.height))
        }
        guard let cg = padded.cgImage else { return image }
        let src = CIImage(cgImage: cg)
        let grow = CIFilter.morphologyMaximum()
        grow.inputImage = src
        grow.radius = Float(width)
        guard let grown = grow.outputImage?.cropped(to: src.extent) else { return image }
        let fill = CIImage(color: CIColor(color: color)).cropped(to: src.extent)
        let blend = CIFilter.blendWithAlphaMask()
        blend.inputImage = fill
        blend.backgroundImage = CIImage.empty().cropped(to: src.extent)
        blend.maskImage = grown
        guard let edge = blend.outputImage else { return image }
        let over = src.composited(over: edge)
        guard let out = CIContext().createCGImage(over, from: src.extent) else { return image }
        return UIImage(cgImage: out)
    }

    /// Saves a PNG with its see-through background kept.
    static func savePNG(_ image: UIImage) async -> Bool {
        guard let data = image.pngData() else { return false }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            return true
        } catch {
            return false
        }
    }
}

/// Where the object sits, as shares of the screen, so the saved wallpaper matches the preview.
struct StudioPlacement: Equatable {
    var x: CGFloat = 0.5
    var y: CGFloat = 0.58
    var scale: CGFloat = 1
    var angle: Double = 0
}

enum StudioEdge: String, CaseIterable, Identifiable {
    case none, white, accent, glow
    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: return "Clean"
        case .white: return "Sticker"
        case .accent: return "Color edge"
        case .glow: return "Glow"
        }
    }
}

enum StudioBackdrop: String, CaseIterable, Identifiable {
    case sharp, blur, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .sharp: return "Photo"
        case .blur: return "Soft blur"
        case .dark: return "Spotlight"
        }
    }
}

/// The wallpaper: backdrop, optional mock clock, and the object on top.
struct StudioCanvas: View {
    let theme: PlugdTheme
    let background: UIImage?
    let object: UIImage?
    let place: StudioPlacement
    let backdrop: StudioBackdrop
    let edge: StudioEdge
    var clock = false
    /// Live time in seconds. When set, the object floats: bobs, sways and its glow breathes (loops every 3 s).
    var t: Double? = nil

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                if let bg = background {
                    Image(uiImage: bg).resizable().scaledToFill().frame(width: w, height: h).clipped()
                        .blur(radius: backdrop == .sharp ? 0 : w * 0.05)
                } else {
                    ThemeArt(theme: theme, variant: 0)
                }
                if backdrop == .dark {
                    RadialGradient(colors: [theme.accent.opacity(0.35), .black.opacity(0.75)],
                                   center: UnitPoint(x: place.x, y: place.y), startRadius: w * 0.05, endRadius: w * 0.95)
                } else if backdrop == .blur {
                    LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                }
                if clock {
                    VStack(spacing: 0) {
                        Text("Thursday, December 18").font(.system(size: w * 0.045, weight: .semibold)).opacity(0.85)
                        Text("9:41").font(.system(size: w * 0.26, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white.opacity(0.95))
                    .position(x: w / 2, y: h * 0.17)
                }
                if let obj = object {
                    let phase = (t ?? 0) * 2 * .pi / 3
                    let bob = t == nil ? 0 : sin(phase) * h * 0.012
                    let sway = t == nil ? 0 : sin(phase + 0.8) * 2.2
                    let breathe = t == nil ? 1 : 1 + 0.25 * sin(phase)
                    let side = w * 0.78 * place.scale
                    let aspect = obj.size.height / max(obj.size.width, 1)
                    let ow = aspect > 1.3 ? side / aspect * 1.3 : side
                    let oh = ow * aspect
                    Ellipse().fill(.black.opacity(edge == .glow ? 0 : 0.35))
                        .frame(width: ow * 0.6, height: ow * 0.08).blur(radius: w * 0.025)
                        .scaleEffect(1 - bob / (h * 0.06))
                        .position(x: w * place.x, y: h * place.y + oh / 2)
                        .rotationEffect(.degrees(place.angle))
                    Image(uiImage: obj).resizable().scaledToFit()
                        .frame(width: ow, height: oh)
                        .shadow(color: edge == .glow ? theme.accent.opacity(0.9) : .black.opacity(0.45),
                                radius: (edge == .glow ? w * 0.05 : w * 0.03) * breathe, y: edge == .glow ? 0 : w * 0.02)
                        .rotationEffect(.degrees(place.angle + sway))
                        .position(x: w * place.x, y: h * place.y - bob)
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }
}

/// Lift anything out of a photo and make it float on your wallpaper.
struct ObjectStudio: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var bgPick: PhotosPickerItem?
    @State private var objPick: PhotosPickerItem?
    @State private var myBackground: UIImage?
    @State private var lifted: UIImage?
    @State private var themeObject = 1
    @State private var place = StudioPlacement()
    @State private var start = StudioPlacement()
    @State private var edge: StudioEdge = .white
    @State private var backdrop: StudioBackdrop = .blur
    @State private var showClock = true
    @State private var working = false
    @State private var note: String?
    @State private var liveProgress: Double?
    @State private var previewLive = false

    private var theme: PlugdTheme { app.theme }
    private var background: UIImage? { myBackground ?? theme.wallPhoto(0) }

    private var rawObject: UIImage? { lifted ?? Cutouts.trimmed(theme, themeObject) }

    /// The object with its edge, made once per change (not on every drag frame).
    @State private var object: UIImage?
    @State private var liftCount = 0
    private var objectKey: String { "\(liftCount)-\(lifted == nil ? themeObject : 0)-\(edge.rawValue)-\(theme.id)" }

    private func makeObject() async {
        guard let o = rawObject else { object = nil; return }
        let w = max(6, o.size.width * 0.02)
        switch edge {
        case .none, .glow: object = o
        case .white: object = SubjectLift.outlined(o, width: w, color: .white)
        case .accent: object = SubjectLift.outlined(o, width: w, color: UIColor(theme.accent))
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground(theme: theme)
                ScrollView {
                    VStack(spacing: 16) {
                        canvas
                        Text("Drag to move. Pinch to size. Twist to turn.")
                            .font(.system(size: 13, design: theme.fontDesign)).foregroundStyle(theme.inkSoft)
                        objectRow
                        pickers
                        styleRows
                        saveButtons
                        Spacer(minLength: 24)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
                if let note {
                    Text(note)
                        .font(.system(size: 15, weight: .semibold, design: theme.fontDesign))
                        .padding(.horizontal, 18).padding(.vertical, 12)
                        .background(.ultraThinMaterial, in: Capsule())
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 30)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationTitle("Object Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .onChange(of: objPick) { _, item in Task { await liftFrom(item) } }
            .onChange(of: bgPick) { _, item in Task { await loadBackground(item) } }
            .task(id: objectKey) { await makeObject() }
        }
        .tint(theme.accent)
    }

    private var canvas: some View {
        let w: CGFloat = 250, h = w * 19.5 / 9
        return TimelineView(.animation(paused: !previewLive)) { tl in
            StudioCanvas(theme: theme, background: background, object: object, place: place,
                         backdrop: backdrop, edge: edge, clock: showClock,
                         t: previewLive ? tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) : nil)
        }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).stroke(theme.ink.opacity(0.15), lineWidth: 1))
            .overlay { if working { ProgressView().controlSize(.large).tint(.white) } }
            .overlay {
                if let p = liveProgress {
                    VStack(spacing: 8) {
                        ProgressView(value: p).tint(.white).frame(width: 140)
                        Text("Making live wallpaper").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                    }
                    .padding(14).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .shadow(color: .black.opacity(0.3), radius: 18, y: 10)
            .gesture(
                DragGesture()
                    .onChanged { v in
                        place.x = min(1, max(0, start.x + v.translation.width / w))
                        place.y = min(1, max(0, start.y + v.translation.height / h))
                    }
                    .onEnded { _ in start = place }
                    .simultaneously(with: MagnifyGesture()
                        .onChanged { v in place.scale = min(2.2, max(0.25, start.scale * v.magnification)) }
                        .onEnded { _ in start = place })
                    .simultaneously(with: RotateGesture()
                        .onChanged { v in place.angle = start.angle + v.rotation.degrees }
                        .onEnded { _ in start = place })
            )
    }

    private var objectRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                PhotosPicker(selection: $objPick, matching: .images) {
                    VStack(spacing: 6) {
                        Image(systemName: "person.and.background.dotted").font(.system(size: 26, weight: .semibold))
                        Text("Lift from photo").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(theme.onAccent)
                    .frame(width: 86, height: 86)
                    .background(theme.accent, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                if let l = lifted {
                    thumb(l, selected: true) { }
                }
                ForEach(1...3, id: \.self) { n in
                    if let c = Cutouts.trimmed(theme, n) {
                        thumb(c, selected: lifted == nil && themeObject == n) {
                            lifted = nil; themeObject = n; Haptics.tap()
                        }
                    }
                }
            }
        }
    }

    private func thumb(_ img: UIImage, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(uiImage: img).resizable().scaledToFit().padding(8)
                .frame(width: 86, height: 86)
                .background(theme.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(selected ? theme.accent : .clear, lineWidth: 3))
        }
        .buttonStyle(PressStyle())
    }

    private var pickers: some View {
        HStack(spacing: 10) {
            PhotosPicker(selection: $bgPick, matching: .images) {
                Label(myBackground == nil ? "My background" : "New background", systemImage: "photo")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(theme.ink.opacity(0.08), in: Capsule())
            }
            if myBackground != nil {
                Button { myBackground = nil } label: {
                    Label("Theme wallpaper", systemImage: "arrow.uturn.backward")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(theme.ink.opacity(0.08), in: Capsule())
                }
            }
        }
        .foregroundStyle(theme.ink)
    }

    private var styleRows: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(StudioEdge.allCases) { e in
                        Chip(theme: theme, label: e.label, selected: edge == e) { edge = e }
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(StudioBackdrop.allCases) { b in
                        Chip(theme: theme, label: b.label, selected: backdrop == b) { backdrop = b }
                    }
                    Chip(theme: theme, label: "Clock preview", symbol: "clock", selected: showClock) { showClock.toggle() }
                    Chip(theme: theme, label: "Float preview", symbol: "wind", selected: previewLive) { previewLive.toggle() }
                    Chip(theme: theme, label: "Reset spot", symbol: "arrow.counterclockwise", selected: false) {
                        place = StudioPlacement(); start = place
                    }
                }
            }
        }
    }

    private var saveButtons: some View {
        VStack(spacing: 10) {
            Button { saveWallpaper() } label: {
                Label("Save wallpaper", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(PrimaryButtonStyle(theme: theme))
            if object != nil {
                Button { Task { await saveLive() } } label: {
                    Label("Save live wallpaper (floats)", systemImage: "livephoto")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(theme.accent.opacity(0.18), in: Capsule())
                        .foregroundStyle(theme.ink)
                }
                .disabled(liveProgress != nil)
            }
            if rawObject != nil {
                Button { Task { await saveSticker() } } label: {
                    Label("Save sticker (see-through PNG)", systemImage: "sparkles.rectangle.stack")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(theme.ink.opacity(0.08), in: Capsule())
                        .foregroundStyle(theme.ink)
                }
            }
        }
    }

    private func flash(_ s: String) {
        withAnimation(.spring) { note = s }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation { note = nil }
        }
    }

    private func liftFrom(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        working = true
        defer { working = false; objPick = nil }
        guard let data = try? await item.loadTransferable(type: Data.self), let img = PhotoBank.thumbnail(data, maxSide: 2000) else {
            flash("Couldn't open that photo"); return
        }
        if let cut = await SubjectLift.lift(img) {
            lifted = cut
            liftCount += 1
            place = StudioPlacement(); start = place
            Haptics.success()
            flash("Lifted")
        } else {
            flash("No clear subject found, try another photo")
        }
    }

    private func loadBackground(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        defer { bgPick = nil }
        if let data = try? await item.loadTransferable(type: Data.self), let img = PhotoBank.thumbnail(data, maxSide: 2000) {
            myBackground = img
        }
    }

    private func saveWallpaper() {
        let s = WallpaperMaker.screenSize
        let view = StudioCanvas(theme: theme, background: background, object: object, place: place,
                                backdrop: backdrop, edge: edge, clock: false)
            .frame(width: s.width, height: s.height)
        let r = ImageRenderer(content: view)
        r.scale = WallpaperMaker.screen?.scale ?? 3
        guard let img = r.uiImage else { flash("Couldn't save"); return }
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
        Haptics.success()
        flash("Wallpaper saved to Photos")
    }

    /// A Live Photo where the object floats over the backdrop. Set it as a Lock Screen wallpaper and it plays.
    private func saveLive() async {
        let bg = background.map { PhotoBank.downscale($0, maxSide: 1400) }
        let obj = object, th = theme, pl = place, bd = backdrop, ed = edge
        liveProgress = 0
        defer { liveProgress = nil }
        do {
            try await LiveExporter.exportFrames(kind: .livePhoto, seconds: 3, progress: { p in liveProgress = p }) { t in
                AnyView(StudioCanvas(theme: th, background: bg, object: obj, place: pl, backdrop: bd, edge: ed, t: t))
            }
            Haptics.success()
            flash("Live wallpaper saved to Photos")
        } catch {
            flash(error.localizedDescription)
        }
    }

    private func saveSticker() async {
        guard let o = object else { return }
        if await SubjectLift.savePNG(o) {
            Haptics.success()
            flash("Sticker saved to Photos")
        } else {
            flash("Allow Photos access in Settings")
        }
    }
}
