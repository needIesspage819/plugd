import SwiftUI
import UIKit
import WidgetKit

/// Floating widget objects: frameless transparent art per theme (Resources/Cutouts/<theme>_c<n>.webp, made by tools/cutouts).
enum Cutouts {
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = StockArt.inWidget ? 6 : 120
        c.totalCostLimit = (StockArt.inWidget ? 10 : 64) * 1_048_576  // decoded bytes; a 1024 px cutout is 4 MB
        return c
    }()
    static func image(_ theme: PlugdTheme, _ n: Int) -> UIImage? {
        let theme = theme.objectSource
        let k = "\(theme.id)_c\(n)" as NSString
        if let c = cache.object(forKey: k) { return c }
        let bundled = StockArt.cutoutURL(k as String)
            .flatMap { UIImage(contentsOfFile: $0.path) }
        // Photo themes keep the objects lifted from their own pictures next to the photos.
        let mine = theme.isCustom ? UIImage(contentsOfFile: PhotoBank.folder.appendingPathComponent(ownName(theme.id, n)).path) : nil
        guard let img = bundled ?? mine else { return nil }
        cache.setObject(img, forKey: k, cost: PhotoBank.cost(img)); return img
    }

    static func ownName(_ id: String, _ n: Int) -> String { "\(id)_c\(n).png" }

    /// Art every theme shares (Resources/Cutouts/shared_<name>.webp), like the fish tank's fish.
    static func shared(_ name: String) -> UIImage? {
        let k = "shared_\(name)" as NSString
        if let c = cache.object(forKey: k) { return c }
        guard let img = StockArt.cutoutURL(k as String)
            .flatMap({ UIImage(contentsOfFile: $0.path) }) else { return nil }
        cache.setObject(img, forKey: k, cost: PhotoBank.cost(img)); return img
    }

    /// Drop cached objects for a theme whose own objects just changed.
    static func forget(_ id: String) {
        for n in 1...41 { for s in ["", "_t"] { cache.removeObject(forKey: "\(id)_c\(n)\(s)" as NSString) } }
    }

    /// The same art cropped to its visible pixels, for full-size use (charging screen).
    static func trimmed(_ theme: PlugdTheme, _ n: Int) -> UIImage? {
        let theme = theme.objectSource
        let k = "\(theme.id)_c\(n)_t" as NSString
        if let c = cache.object(forKey: k) { return c }
        guard let img = image(theme, n), let cg = img.cgImage else { return nil }
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return img }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var x0 = w, y0 = h, x1 = -1, y1 = -1
        for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4 + 3] > 24 {
            x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
        } }
        guard x1 > x0, y1 > y0, let c = cg.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)) else { return img }
        let out = UIImage(cgImage: c, scale: img.scale, orientation: .up)
        cache.setObject(out, forKey: k, cost: PhotoBank.cost(out)); return out
    }
}

/// The shared framing for the Art tile in WidgetKit and app previews.
struct ArtTileImage: View {
    private let image: UIImage
    private let fitsObject: Bool

    init?(theme: PlugdTheme) {
        // Kiln Court's c2 is an isolated vessel, not a wide art panel.
        let fitsObject = theme.objectSource.id == "kilnCourt"
        let fittedImage = fitsObject ? Cutouts.trimmed(theme, 2) : nil
        guard let image = fittedImage ?? Cutouts.image(theme, 2) else { return nil }
        self.image = image
        self.fitsObject = fitsObject
    }

    var body: some View {
        let art = Image(uiImage: image).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor)
        if fitsObject {
            GeometryReader { g in
                art.scaledToFit()
                    .padding(min(g.size.width, g.size.height) * 0.08)
                    .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            art.scaledToFill()
        }
    }
}

/// Floating real-photo object for a theme (widget + in-app preview).
struct StickerFace: View {
    let theme: PlugdTheme
    /// 1 = floating object, 3 = pop-out frame (falls back to 1 when a theme has none).
    var variant: Int = 1
    var body: some View {
        if let img = Cutouts.image(theme, variant) ?? Cutouts.image(theme, 1) {
            LiveFloat(radius: 3.5, period: 9) {
                Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ThemeArt(theme: theme, variant: 1)
        }
    }
}

/// Pop-out: a framed photo card with the theme's object standing in it and rising out over its top edge,
/// like a 3D sticker on the Home Screen. Medium adds the time, big, on the card's left.
struct PopOutFace: View {
    let theme: PlugdTheme
    var photo = 0
    var date: Date? = nil

    var body: some View {
        GeometryReader { g in
            let W = g.size.width, H = g.size.height, s = min(W, H)
            let wide = W > H * 1.4
            let cardW = W * (wide ? 0.9 : 0.82), cardH = H * 0.6
            let r = s * 0.13
            ZStack(alignment: .bottom) {
                Group {
                    if let ph = theme.widgetPhoto(photo) {
                        Image(uiImage: ph).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
                    } else {
                        ThemeArt(theme: theme, variant: 2)
                    }
                }
                .frame(width: cardW, height: cardH)
                .overlay(LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.4)], startPoint: .top, endPoint: .bottom))
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(.white.opacity(0.75), lineWidth: max(1.5, s * 0.016)))
                .shadow(color: .black.opacity(0.4), radius: s * 0.05, y: s * 0.03)
                .overlay(alignment: .bottomLeading) {
                    if wide, let date {
                        Text(date, style: .time)
                            .font(.system(size: cardH * 0.36, weight: .bold, design: theme.fontDesign))
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                            .foregroundStyle(.white)
                            .photoLegible()
                            .frame(maxWidth: cardW * 0.55, alignment: .leading)
                            .padding(.leading, r * 0.9).padding(.bottom, r * 0.6)
                    }
                }
                .padding(.bottom, H * 0.07)
                // The object's feet sit inside the card; the rest rises out over its top edge.
                if let obj = Cutouts.trimmed(theme, 1) {
                    Image(uiImage: obj).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
                        .frame(maxWidth: wide ? W * 0.4 : W * 0.76, maxHeight: H * 0.86, alignment: .bottom)
                        .shadow(color: .black.opacity(0.45), radius: s * 0.035, y: s * 0.025)
                        .frame(maxWidth: .infinity, alignment: wide ? .trailing : .center)
                        .padding(.trailing, wide ? W * 0.08 : 0)
                        .padding(.bottom, H * 0.1)
                }
            }
            .frame(width: W, height: H)
        }
    }
}

/// Battery as the theme's real object: grey above the level, full colour below, with the % under it.
struct ObjectBatteryFace: View {
    let theme: PlugdTheme
    let level: Double?
    var charging = false
    var body: some View {
        let lv = max(0, min(1, level ?? 0))
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            VStack(spacing: s * 0.02) {
                if let img = Cutouts.trimmed(theme, theme.objectSource.id == "heroSplash" ? 3 : 1) {
                    ZStack {
                        Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit()
                            .saturation(0).brightness(-0.3).opacity(0.5)
                        Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit()
                            .mask(alignment: .bottom) {
                                GeometryReader { m in
                                    VStack(spacing: 0) {
                                        Spacer(minLength: 0)
                                        Rectangle().frame(height: m.size.height * lv)
                                    }
                                }
                            }
                    }
                    .aspectRatio(img.size, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ThemeArt(theme: theme, variant: 1).clipShape(Circle())
                }
                HStack(spacing: 3) {
                    if charging { Image(systemName: "bolt.fill").font(.system(size: s * 0.09, weight: .bold)) }
                    Text(level == nil ? "--" : "\(Int((lv * 100).rounded()))%")
                        .font(.system(size: s * 0.13, weight: .bold, design: theme.fontDesign)).monospacedDigit()
                }
                .foregroundStyle(.white)
                .photoLegible()
            }
            .padding(s * 0.06)
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// Power jar (battery widget): baked `_c10` empty glass jar and `_c11` the same jar full of the theme photo.
/// The full jar is revealed from the bottom up to the battery level, with a glowing surface line.
struct PowerJarFace: View {
    let theme: PlugdTheme
    let level: Double?
    var charging = false
    /// Habit jar: shown in place of the percent (like "3/8"), with its own symbol.
    var label: String? = nil
    var symbol: String? = nil
    // Inside of the jar body in the 512px art: rows 0.235 (just under the lid) to 0.897 (glass floor).
    let top = 0.235, bottom = 0.897
    var body: some View {
        let lv = max(0, min(1, level ?? 0))
        if let empty = Cutouts.image(theme, 10), let full = Cutouts.image(theme, 11) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                let y = s * (bottom - (bottom - top) * lv)
                ZStack(alignment: .topLeading) {
                    Image(uiImage: empty).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor)
                        .frame(width: s, height: s)
                    Image(uiImage: full).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor)
                        .frame(width: s, height: s)
                        .mask(alignment: .top) { Rectangle().frame(width: s, height: s - y).offset(y: y) }
                    // Live: glowing motes rise through the fill (faster while charging), kept inside the glass.
                    if lv > 0.04 {
                        ZStack(alignment: .topLeading) {
                            LiveDrift(sprites: LiveParticles.sparkles, direction: .up, crossing: charging ? 3.2 : 6.5, size: 0.06...0.1,
                                      lanes: [0.2, 0.42, 0.6, 0.8], perLane: 1, seed: 4, faceAlong: false, opacity: charging ? 0.95 : 0.6)
                                .frame(width: s * 0.5, height: max(1, s * bottom - y))
                                .offset(x: s * 0.25, y: y)
                        }
                        .frame(width: s, height: s, alignment: .topLeading)
                        .mask(Image(uiImage: full).resizable().frame(width: s, height: s))
                        .blendMode(.screen)
                        .allowsHitTesting(false)
                    }
                    if lv > 0.01 && lv < 0.99 {
                        Capsule().fill(LinearGradient(colors: [.clear, theme.accent.opacity(0.9), .white.opacity(0.9), theme.accent.opacity(0.9), .clear],
                                                      startPoint: .leading, endPoint: .trailing))
                            .frame(width: s * 0.54, height: max(2, s * 0.012))
                            .blur(radius: s * 0.004)
                            .shadow(color: theme.accent.opacity(0.8), radius: s * 0.03)
                            .offset(x: s * 0.23, y: y - s * 0.006)
                    }
                    HStack(spacing: 2) {
                        if let sym = symbol { Image(systemName: sym).font(.system(size: s * 0.075, weight: .heavy)) }
                        else if charging { Image(systemName: "bolt.fill").font(.system(size: s * 0.075, weight: .heavy)) }
                        Text(label ?? (level == nil ? "--" : "\(Int((lv * 100).rounded()))%"))
                            .font(.system(size: s * 0.12, weight: .heavy, design: theme.fontDesign)).monospacedDigit()
                    }
                    .foregroundStyle(.white)
                    .photoLegible(pool: false)
                    .frame(width: s, height: s * 0.2)
                    .offset(y: s * 0.30)
                }
                .frame(width: s, height: s)
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            ObjectBatteryFace(theme: theme, level: level, charging: charging)
        }
    }
}

/// Instant camera (small widget): baked `_c12` camera body; a print of one of the theme's photos slides out of the
/// slot under it. The photo changes every hour.
struct InstantCameraFace: View {
    let theme: PlugdTheme
    var date: Date = .now
    /// Taps on the widget: each one prints the next photo.
    var taps = 0
    var body: some View {
        if let cam = Cutouts.image(theme, 12) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                let hour = Int(date.timeIntervalSince1970 / 3600) + taps
                let pw = s * 0.48
                ZStack(alignment: .top) {
                    VStack(spacing: 0) {
                        Group {
                            if let ph = theme.widgetPhoto(hour) {
                                Image(uiImage: ph).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
                            } else { ThemeArt(theme: theme, variant: 1) }
                        }
                        .frame(width: pw * 0.9, height: pw * 0.9).clipped()
                        .padding(.top, pw * 0.05)
                        Spacer(minLength: 0)
                    }
                    .frame(width: pw, height: pw * 1.2)
                    .background(Color(red: 0.98, green: 0.97, blue: 0.95))
                    .shadow(color: .black.opacity(0.35), radius: s * 0.012, y: s * 0.008)
                    .rotationEffect(.degrees(-3))
                    .offset(y: s * 0.53)
                    .id(hour)
                    .transition(.push(from: .top))
                    Image(uiImage: cam).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor)
                        .frame(width: s, height: s)
                        // Live: light slides round the lens glass, like a real lens catching the room.
                        .overlay {
                            Circle()
                                .fill(AngularGradient(colors: [.clear, .clear, .white.opacity(0.65), theme.accent.opacity(0.35), .clear, .clear],
                                                      center: .center))
                                .mask(Circle().strokeBorder(lineWidth: s * 0.022))
                                .blendMode(.screen)
                                .frame(width: s * 0.158, height: s * 0.158)
                                .liveRotation(.seconds(7))
                                .position(x: s * 0.5, y: s * 0.328)
                                .allowsHitTesting(false)
                        }
                }
                .frame(width: s, height: s).clipped()
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            PhotoStackFace(theme: theme, date: date)
        }
    }
}

/// Retro TV (small widget): baked `_c14` cabinet with a see-through tube, a theme photo behind it masked by
/// `_c16`, and the tube glass `_c15` on top. The photo changes every hour, like flipping the channel.
struct RetroTVFace: View {
    let theme: PlugdTheme
    var date: Date = .now
    /// Taps on the widget: each one flips to the next channel.
    var taps = 0
    var body: some View {
        if let cab = Cutouts.image(theme, 14), let glass = Cutouts.image(theme, 15), let mask = Cutouts.image(theme, 16) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                let hour = Int(date.timeIntervalSince1970 / 3600) + taps
                ZStack(alignment: .topLeading) {
                    Group {
                        if let ph = theme.widgetPhoto(hour) {
                            Image(uiImage: ph).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
                        } else { ThemeArt(theme: theme, variant: 1) }
                    }
                    .frame(width: s * 0.54, height: s * 0.54)
                    .overlay {
                        // A real tube: fine scanlines, and a soft bright band rolling down the picture, live.
                        Canvas { ctx, size in
                            var y: CGFloat = 0
                            while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: max(0.5, s * 0.003))), with: .color(.black.opacity(0.22))); y += s * 0.009 }
                        }
                        LiveDrift(sprites: LiveParticles.scanBar, direction: .down, crossing: 3.5, size: 1.4...1.4,
                                  lanes: [0.5], perLane: 1, seed: 0, faceAlong: false)
                    }
                    .clipped()
                    .id(hour)
                    .transition(.opacity)
                    .offset(x: s * 0.149, y: s * 0.279)
                    .frame(width: s, height: s, alignment: .topLeading)
                    .mask(Image(uiImage: mask).resizable().frame(width: s, height: s))
                    Image(uiImage: glass).resizable().widgetAccentedRenderingMode(.fullColor).frame(width: s, height: s)
                    Text(String(format: "CH %02d", hour % 12 + 2))
                        .font(.system(size: s * 0.05, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.55, green: 1, blue: 0.55))
                        .shadow(color: .green.opacity(0.8), radius: s * 0.01)
                        .rotationEffect(.degrees(-3))
                        .offset(x: s * 0.2, y: s * 0.32)
                    Image(uiImage: cab).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor)
                        .frame(width: s, height: s)
                }
                .frame(width: s, height: s).clipped()
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            PhotoStackFace(theme: theme, date: date)
        }
    }
}

/// Snow globe (small widget): baked `_c21` base with an empty glass dome, a theme photo inside it (masked by
/// `_c23`), snow drawn on top that swirls up when the globe is tapped and settles on the floor, then the dome's
/// glass (`_c22`). Each tap also turns to the next photo.
struct SnowGlobeFace: View {
    let theme: PlugdTheme
    var shakes = 0
    var swirl = false
    var date: Date = .now
    // Dome in the 512px art: centre (0.5, 0.415), radius 0.311.
    let cx = 0.4995, cy = 0.4145, rad = 0.3115

    private func h(_ i: Int, _ k: Int) -> Double {
        var x = UInt64(truncatingIfNeeded: (i &* 73_856_093) ^ (k &* 19_349_663) ^ (shakes &* 83_492_791))
        x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33
        return Double(x % 10_000) / 10_000
    }
    /// Where flake `i` is, as a fraction of the art.
    private func spot(_ i: Int) -> CGPoint {
        if swirl || i % 6 == 0 {
            let a = h(i, 1) * 2 * .pi, r = sqrt(h(i, 2)) * rad * 0.9
            return CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
        }
        let y = cy + rad * (0.86 - 0.16 * h(i, 3) * h(i, 3))
        let half = sqrt(max(0, rad * rad - (y - cy) * (y - cy))) * 0.9
        return CGPoint(x: cx + (h(i, 4) * 2 - 1) * half, y: y)
    }

    var body: some View {
        if let base = Cutouts.image(theme, 21), let glass = Cutouts.image(theme, 22), let mask = Cutouts.image(theme, 23) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                let day = Int(date.timeIntervalSince1970 / 86_400)
                ZStack(alignment: .topLeading) {
                    ZStack(alignment: .topLeading) {
                        Group {
                            if let ph = theme.widgetPhoto(day + shakes) {
                                Image(uiImage: ph).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
                            } else { ThemeArt(theme: theme, variant: 2) }
                        }
                        .frame(width: s * rad * 2, height: s * rad * 2)
                        .clipped()
                        .offset(x: s * (cx - rad), y: s * (cy - rad))
                        ForEach(0..<54, id: \.self) { i in
                            let p = spot(i), d = s * (0.008 + 0.012 * h(i, 5))
                            Circle().fill(.white.opacity(0.75 + 0.25 * h(i, 6)))
                                .frame(width: d, height: d)
                                .shadow(color: .black.opacity(0.25), radius: 0.5)
                                .position(x: s * p.x, y: s * p.y)
                        }
                        // Live: snow keeps falling inside the dome, animated by the system.
                        LiveDrift(sprites: LiveParticles.snow, direction: .down, crossing: 7, size: 0.035...0.06,
                                  lanes: [0.15, 0.3, 0.45, 0.6, 0.75, 0.88], perLane: 2, seed: shakes, faceAlong: false)
                            .frame(width: s * rad * 2, height: s * rad * 2)
                            .offset(x: s * (cx - rad), y: s * (cy - rad))
                    }
                    .frame(width: s, height: s, alignment: .topLeading)
                    .mask(Image(uiImage: mask).resizable().frame(width: s, height: s))
                    .animation(.easeOut(duration: 1.8), value: swirl)
                    .animation(.easeInOut(duration: 1.2), value: shakes)
                    Image(uiImage: glass).resizable().widgetAccentedRenderingMode(.fullColor).frame(width: s, height: s)
                    Image(uiImage: base).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor)
                        .frame(width: s, height: s)
                }
                .frame(width: s, height: s).clipped()
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            PhotoStackFace(theme: theme, date: date)
        }
    }
}

/// Shelf wall (large widget): two empty floating shelves (`_c24`) with live objects standing on them: the
/// retro TV (new channel every hour) and the snow globe on top, the record player below.
struct ShelfWallFace: View {
    let theme: PlugdTheme
    var date: Date = .now
    var taps = 0
    var body: some View {
        if let plank = Cutouts.image(theme, 24) {
            GeometryReader { g in
                let W = g.size.width, H = g.size.height
                let ph = W * 200 / 1024
                let y1 = H * 0.47, y2 = H * 0.93
                ZStack(alignment: .topLeading) {
                    shelf(plank, W: W, ph: ph, top: y1)
                    stand(RetroTVFace(theme: theme, date: date, taps: taps), w: W * 0.46, aspect: 1, cx: W * 0.29, foot: y1 + W * 0.012, at: 0.896)
                    stand(SnowGlobeFace(theme: theme, shakes: taps, date: date), w: W * 0.42, aspect: 1, cx: W * 0.73, foot: y1 + W * 0.012, at: 0.895)
                    shelf(plank, W: W, ph: ph, top: y2)
                    stand(RecordPlayerFace(theme: theme), w: W * 0.9, aspect: 480.0 / 1024, cx: W * 0.5, foot: y2 + W * 0.012, at: 0.935)
                }
                .frame(width: W, height: H)
            }
        } else {
            CorkBoardFace(theme: theme)
        }
    }

    private func shelf(_ img: UIImage, W: CGFloat, ph: CGFloat, top: CGFloat) -> some View {
        Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor)
            .frame(width: W, height: ph)
            .position(x: W / 2, y: top - 0.2 * ph + ph / 2)
    }

    /// Stands `v` (drawn `w` wide) so the point `at` of the way down its art rests on `foot`.
    private func stand<V: View>(_ v: V, w: CGFloat, aspect: CGFloat, cx: CGFloat, foot: CGFloat, at: CGFloat) -> some View {
        let h = w * aspect
        return v.frame(width: w, height: h).position(x: cx, y: foot - at * h + h / 2)
    }
}

/// Neon sign clock (medium widget): a glowing neon tube clock on a clear acrylic plate, hung on the theme's
/// own wall (`_c25`: red brick, painted brick, dark brick or concrete) with its cord running off the edge.
/// Taps cycle the tube colour.
struct NeonSignFace: View {
    let theme: PlugdTheme
    var date: Date = .now
    var taps = 0

    var tube: Color {
        let pick = [theme.accentHex, theme.palette[min(2, theme.palette.count - 1)], "FF3D9A", "3DF5FF", "FFD23D"]
        return Color(hex: pick[taps % pick.count])
    }

    var symbol: String {
        let key = (theme.id + " " + theme.tags.joined(separator: " ") + " " + theme.vibe).lowercased()
        let map: [(String, String)] = [("christmas", "snowflake"), ("snow", "snowflake"), ("winter", "snowflake"),
            ("rose", "heart"), ("love", "heart"), ("valentine", "heart"), ("money", "dollarsign"), ("cash", "dollarsign"),
            ("music", "music.note"), ("space", "moon.stars"), ("night", "moon.stars"), ("moon", "moon.stars"),
            ("fire", "flame"), ("ember", "flame"), ("game", "gamecontroller"), ("pixel", "gamecontroller"),
            ("ocean", "drop"), ("beach", "sun.max"), ("summer", "sun.max"), ("spider", "bolt"), ("hero", "bolt")]
        return map.first { key.contains($0.0) }?.1 ?? "sparkles"
    }

    var body: some View {
        GeometryReader { g in
            let W = g.size.width, H = g.size.height
            ZStack {
                if let wall = Cutouts.image(theme, 25) {
                    Image(uiImage: wall).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
                        .frame(width: W, height: H).clipped()
                } else {
                    Color(hex: "2A2326")
                }
                // Room lights off, so the tubes carry the scene even on a pale wall.
                Color.black.opacity(theme.isDark ? 0.25 : 0.42)
                // Light the tubes throw on the wall.
                RadialGradient(colors: [tube.opacity(0.55), tube.opacity(0.12), .clear],
                               center: .center, startRadius: 0, endRadius: W * 0.55)
                    .blendMode(.screen)
                // Cord from the plate's corner off the bottom edge.
                Path { p in
                    p.move(to: CGPoint(x: W * 0.80, y: H * 0.80))
                    p.addCurve(to: CGPoint(x: W * 0.93, y: H + 4),
                               control1: CGPoint(x: W * 0.82, y: H * 0.98), control2: CGPoint(x: W * 0.90, y: H * 0.86))
                }
                .stroke(Color.black.opacity(0.85), style: StrokeStyle(lineWidth: max(1.5, W * 0.006), lineCap: .round))
                .shadow(color: .black.opacity(0.4), radius: 2, x: 2, y: 3)
                // Clear acrylic plate with four chrome standoffs.
                RoundedRectangle(cornerRadius: H * 0.08, style: .continuous)
                    .fill(.white.opacity(0.07))
                    .overlay(RoundedRectangle(cornerRadius: H * 0.08, style: .continuous).strokeBorder(.white.opacity(0.28), lineWidth: 1))
                    .shadow(color: .black.opacity(0.35), radius: 4, x: 3, y: 5)
                    .frame(width: W * 0.78, height: H * 0.66)
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(LinearGradient(colors: [.white, Color(hex: "8A8F98")], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: H * 0.055, height: H * 0.055)
                        .shadow(color: .black.opacity(0.5), radius: 1.5, x: 1, y: 2)
                        .position(x: W * (i % 2 == 0 ? 0.15 : 0.85), y: H * (i < 2 ? 0.21 : 0.79))
                }
                tubes(W: W, H: H)
                    // Live: a bright pulse of current runs along the tubes every few seconds.
                    .overlay {
                        LiveDrift(sprites: LiveParticles.sweep, direction: .right, crossing: 3.4, size: 1.6...1.6,
                                  lanes: [0.5], perLane: 1, seed: 0, faceAlong: false, opacity: 0.9)
                            .mask(tubes(W: W, H: H))
                            .blendMode(.plusLighter)
                            .allowsHitTesting(false)
                    }
            }
            .frame(width: W, height: H)
        }
    }

    private func tubes(W: CGFloat, H: CGFloat) -> some View {
        HStack(spacing: W * 0.035) {
            neon(Image(systemName: symbol).font(.system(size: H * 0.26, weight: .light)))
            neon(Text(date, style: .time).font(.system(size: H * 0.30, weight: .light, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5))
        }
        .frame(width: W * 0.70)
    }

    /// A lit glass tube: a pale core with the colour glowing around it in layers.
    private func neon<V: View>(_ v: V) -> some View {
        v.foregroundStyle(Color.white.opacity(0.92))
            .shadow(color: tube, radius: 1.5)
            .shadow(color: tube, radius: 4)
            .shadow(color: tube.opacity(0.9), radius: 10)
            .shadow(color: tube.opacity(0.6), radius: 22)
    }
}

/// Lava lamp (small widget): the lamp's cap and base (`_c26`), glass (`_c27`) and glass shape (`_c28`), with real
/// moving wax poured in: soft blobs that merge and split like the real thing, drifting a little every few
/// minutes. Taps change the wax and liquid colours.
struct LavaLampFace: View {
    let theme: PlugdTheme
    var date: Date = .now
    var taps = 0

    /// Liquid and wax come from the theme's own palette: a deep, saturated theme colour for the liquid and the
    /// accent, lifted to glow, for the wax. Each tap picks the next pair from the same palette (Christmas stays red on green).
    var colors: (liquid: Color, wax: Color) {
        let p = Self.pairs(theme)[taps % 3]
        return (Color(hex: p.0), Color(hex: p.1))
    }

    static func pairs(_ t: PlugdTheme) -> [(String, String)] {
        func rgb(_ h: String) -> (Double, Double, Double) {
            let v = UInt32(h.prefix(6), radix: 16) ?? 0
            return (Double((v >> 16) & 255), Double((v >> 8) & 255), Double(v & 255))
        }
        func lum(_ h: String) -> Double { let c = rgb(h); return 0.299 * c.0 + 0.587 * c.1 + 0.114 * c.2 }
        func sat(_ h: String) -> Double { let c = rgb(h); let mx = max(c.0, c.1, c.2); return mx == 0 ? 0 : (mx - min(c.0, c.1, c.2)) / mx }
        func hex(_ c: (Double, Double, Double)) -> String {
            String(format: "%02X%02X%02X", Int(max(0, min(255, c.0))), Int(max(0, min(255, c.1))), Int(max(0, min(255, c.2))))
        }
        /// A deep, tinted liquid (about a quarter bright) and a bright wax (lifted until it glows), never grey.
        func scaled(_ h: String, _ k: Double) -> String { let c = rgb(h); return hex((c.0 * k, c.1 * k, c.2 * k)) }
        func deep(_ h: String) -> String { scaled(h, 70 / max(lum(h), 4)) }
        func lit(_ h: String) -> String { scaled(h, max(1, 165 / max(lum(h), 4))) }
        func far(_ a: String, _ b: String) -> Bool {
            let x = rgb(a), y = rgb(b); return abs(x.0 - y.0) + abs(x.1 - y.1) + abs(x.2 - y.2) > 150
        }
        let all = t.palette + [t.accentHex]
        let byLum = all.sorted { lum($0) < lum($1) }
        let bySat = all.sorted { sat($0) > sat($1) }
        let liquid = bySat.first { far($0, t.accentHex) && sat($0) > 0.3 } ?? byLum.first ?? "101018"
        let wax2 = bySat.filter { lum($0) > 60 }.first { far($0, t.accentHex) } ?? byLum.last ?? t.accentHex
        let mid = byLum.count > 1 ? byLum[byLum.count / 2] : t.accentHex
        return [(deep(liquid), lit(t.accentHex)), (deep(mid), lit(wax2)), (deep(t.accentHex), lit(byLum.last ?? "FFFFFF"))]
    }

    var body: some View {
        if let lamp = Cutouts.image(theme, 26), let glass = Cutouts.image(theme, 27), let mask = Cutouts.image(theme, 28) {
            GeometryReader { g in
                let S = min(g.size.width, g.size.height)
                ZStack {
                    // Warm light the wax throws around the lamp.
                    Image(uiImage: mask).resizable().renderingMode(.template).foregroundStyle(colors.wax)
                        .blur(radius: S * 0.08).opacity(0.55)
                    ZStack {
                        LinearGradient(colors: [colors.liquid.opacity(0.75), colors.liquid], startPoint: .top, endPoint: .bottom)
                        colors.wax.mask(liveWax(S))
                        LinearGradient(colors: [.white.opacity(0.18), .clear, .black.opacity(0.25)], startPoint: .leading, endPoint: .trailing)
                    }
                    .mask(Image(uiImage: mask).resizable())
                    Image(uiImage: glass).resizable()
                    Image(uiImage: lamp).resizable().widgetAccentedRenderingMode(.fullColor)
                }
                .frame(width: S, height: S)
                .scaleEffect(1.18)  // the lamp is tall and thin, so let it fill the square
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            CorkBoardFace(theme: theme)
        }
    }

    /// Live wax: blobs rise off the pool and smaller ones sink back, all the time, with no timeline reloads.
    /// White blobs on black, blurred and pushed through a hard contrast, melt into one another like real wax.
    private func liveWax(_ S: CGFloat) -> some View {
        ZStack {
            Color.black
            Ellipse().fill(.white).frame(width: S * 0.26, height: S * 0.11).position(x: S * 0.5, y: S * 0.67)
            LiveDrift(sprites: LiveParticles.lava, direction: .up, crossing: 16, size: 0.1...0.15,
                      lanes: [0.47, 0.53], perLane: 1, seed: 3 + taps, faceAlong: false)
            LiveDrift(sprites: LiveParticles.lava, direction: .down, crossing: 26, size: 0.07...0.1,
                      lanes: [0.5], perLane: 1, seed: 5, faceAlong: false)
        }
        .frame(width: S, height: S)
        .compositingGroup()
        .blur(radius: S * 0.018)
        .contrast(14)
        .luminanceToAlpha()
    }

    /// Metaballs: blurred dots pushed through an alpha threshold melt into one another like warm wax.
    private func wax(_ S: CGFloat) -> some View {
        let t = date.timeIntervalSince1970 / 900  // one slow rise every quarter hour or so
        let c = colors.wax
        return Canvas { ctx, _ in
            ctx.addFilter(.alphaThreshold(min: 0.5, color: c))
            ctx.addFilter(.blur(radius: S * 0.022))
            ctx.drawLayer { l in
                // The pool of wax resting on the warm coil.
                l.fill(Path(ellipseIn: CGRect(x: S * 0.38, y: S * 0.62, width: S * 0.24, height: S * 0.1)), with: .color(.black))
                for i in 0..<7 {
                    let k = Double(i)
                    let speed = 0.55 + 0.17 * k.truncatingRemainder(dividingBy: 3)
                    let ph = (t * speed + k * 0.37).truncatingRemainder(dividingBy: 1)
                    let y = 0.66 - 0.44 * (0.5 - 0.5 * cos(ph * 2 * .pi))  // rises, cools, sinks
                    let half = 0.045 + 0.10 * (y - 0.22) / 0.44          // the glass widens as it goes down
                    let x = 0.5 + half * sin(k * 2.1 + t * 0.7)
                    let r = S * (0.026 + 0.008 * k.truncatingRemainder(dividingBy: 4))
                    l.fill(Path(ellipseIn: CGRect(x: S * x - r, y: S * y - r * 1.3, width: r * 2, height: r * 2.6)), with: .color(.black))
                }
            }
        }
        .frame(width: S, height: S)
    }
}

/// Potted plant (small widget): the theme's glazed pot (`_c38`) with a plant that grows a stage every two days
/// you water it (`shared_plant0...4`), droops when it has gone two days dry, and shines with droplets just after
/// a watering.
struct PlantFace: View {
    let theme: PlugdTheme
    var stage = 3
    var daysDry = 0
    var wateredToday = false

    var body: some View {
        if let pot = Cutouts.image(theme, 38), let plant = Cutouts.shared("plant\(max(0, min(4, stage)))") {
            GeometryReader { g in
                let S = min(g.size.width, g.size.height)
                let droop = daysDry >= 2
                ZStack {
                    Image(uiImage: pot).resizable().widgetAccentedRenderingMode(.fullColor)
                    Image(uiImage: plant).resizable().widgetAccentedRenderingMode(.fullColor)
                        .saturation(droop ? 0.45 : 1)
                        .brightness(droop ? -0.05 : 0)
                        .scaleEffect(x: droop ? 1.06 : 1, y: droop ? 0.9 : 1, anchor: UnitPoint(x: 0.5, y: 0.6))
                    if wateredToday { droplets(S) }
                    // Live: dust motes float up through the light around a healthy plant.
                    if !droop {
                        LiveDrift(sprites: LiveParticles.sparkles, direction: .up, crossing: 16, size: 0.022...0.04,
                                  lanes: [0.22, 0.4, 0.62, 0.8], perLane: 1, seed: stage, faceAlong: false, opacity: 0.55)
                            .frame(width: S, height: S * 0.62)
                            .mask(LinearGradient(colors: [.clear, .black, .black, .clear], startPoint: .top, endPoint: .bottom))
                            .offset(y: -S * 0.17)
                            .allowsHitTesting(false)
                    }
                    Image(systemName: wateredToday ? "drop.fill" : "drop")
                        .font(.system(size: S * 0.07, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: S * 0.13, height: S * 0.13)
                        .background(Circle().fill(Color(hex: wateredToday ? "2F8FD8" : (droop ? "C9772B" : "000000")).opacity(wateredToday || droop ? 0.9 : 0.4)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
                        .position(x: S * 0.83, y: S * 0.86)
                }
                .frame(width: S, height: S)
                .scaleEffect(1.06, anchor: .top)
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            StickerFace(theme: theme)
        }
    }

    /// Fresh water beads on the leaves.
    private func droplets(_ S: CGFloat) -> some View {
        Canvas { ctx, size in
            let spots: [(Double, Double)] = [(0.38, 0.38), (0.55, 0.3), (0.62, 0.45), (0.45, 0.5), (0.3, 0.47), (0.68, 0.36), (0.5, 0.42)]
            for (x, y) in spots.prefix(2 + stage) {
                let r = size.width * 0.011
                let rect = CGRect(x: size.width * x - r, y: size.height * y - r, width: r * 2, height: r * 2.3)
                ctx.fill(Path(ellipseIn: rect), with: .color(Color(hex: "D8F1FF").opacity(0.55)))
                ctx.fill(Path(ellipseIn: rect.insetBy(dx: r * 0.55, dy: r * 0.6).offsetBy(dx: -r * 0.3, dy: -r * 0.4)), with: .color(.white.opacity(0.95)))
            }
        }
        .frame(width: S, height: S)
    }
}

/// Candle battery (small widget): a wax pillar (`_c37`) that burns down to the battery level in the theme's
/// holder (`_c36`), with a live flame and its warm glow. Charging makes the flame burn tall and bright.
/// Box numbers match make_candle.py.
struct CandleFace: View {
    let theme: PlugdTheme
    let level: Double?
    var charging = false
    var date: Date = .now

    static let x0 = 0.38, x1 = 0.62, base = 0.80

    /// Colour of the wax, read from the middle of the pillar art so the melted top matches it.
    private static var waxCache: [String: Color] = [:]
    private static func waxColor(_ img: UIImage, key: String) -> Color {
        if let c = waxCache[key] { return c }
        var px = [UInt8](repeating: 0, count: 4)
        var c = Color(hex: "F2EAD6")
        if let cg = img.cgImage, let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
            let w = CGFloat(cg.width), h = CGFloat(cg.height)
            ctx.draw(cg, in: CGRect(x: -w * 0.47, y: -h * 0.5, width: w, height: h))
            if px[3] > 0 { c = Color(red: Double(px[0]) / 255 * 1.1, green: Double(px[1]) / 255 * 1.1, blue: Double(px[2]) / 255 * 1.1) }
        }
        waxCache[key] = c; return c
    }

    var body: some View {
        if let holder = Cutouts.image(theme, 36), let pillar = Cutouts.image(theme, 37) {
            GeometryReader { g in
                let S = min(g.size.width, g.size.height)
                let lv = max(0, min(1, level ?? 0.5))
                let top = S * (Self.base - (0.10 + 0.58 * lv))
                let w = S * (Self.x1 - Self.x0)
                let eh = w * 0.16
                let wax = Self.waxColor(pillar, key: theme.id)
                let tick = date.timeIntervalSince1970 / 60
                let flick = 1 + 0.06 * sin(tick * 2.7) + (charging ? 0.25 : 0)
                ZStack(alignment: .topLeading) {
                    // Warm light on the wall around the flame.
                    RadialGradient(colors: [Color(hex: "FFAA50").opacity(charging ? 0.6 : 0.42), .clear], center: .center, startRadius: 0, endRadius: S * 0.42)
                        .frame(width: S, height: S * 0.9)
                        .position(x: S * 0.5, y: top - S * 0.02)
                        .blendMode(.screen)
                    Image(uiImage: pillar).resizable().widgetAccentedRenderingMode(.fullColor).frame(width: S, height: S)
                        .mask(alignment: .bottom) { Rectangle().frame(height: max(0, S - top)) }
                    // Melted top with a glowing pool round the wick.
                    Ellipse().fill(wax).frame(width: w, height: eh * 2).position(x: S * 0.5, y: top)
                    Ellipse().fill(RadialGradient(colors: [Color(hex: "FFC27A").opacity(0.85), Color(hex: "FFC27A").opacity(0)], center: .center, startRadius: 0, endRadius: w * 0.4))
                        .frame(width: w * 0.78, height: eh * 1.3).position(x: S * 0.5, y: top)
                    Capsule().fill(Color(hex: "1E1612")).frame(width: max(1.5, S * 0.007), height: S * 0.035)
                        .rotationEffect(.degrees(4)).position(x: S * 0.5, y: top - S * 0.014)
                    if let flame = Cutouts.shared("flame") {
                        let fh = S * 0.17 * flick
                        Image(uiImage: flame).resizable().widgetAccentedRenderingMode(.fullColor).frame(width: fh * 120 / 260, height: fh)
                            .rotationEffect(.degrees(3 * sin(tick * 1.9)), anchor: .bottom)
                            .shadow(color: Color(hex: "FFB040").opacity(0.9), radius: S * 0.04)
                            .position(x: S * 0.5, y: top - S * 0.02 - fh * 0.4)
                    }
                    // Sparks lifting off the flame, live.
                    LiveDrift(sprites: LiveParticles.embers, direction: .up, crossing: 4, size: 0.12...0.2,
                              lanes: [0.35, 0.55, 0.7], perLane: 1, seed: 1, faceAlong: false, opacity: charging ? 1 : 0.75)
                        .frame(width: S * 0.22, height: max(1, top - S * 0.08))
                        .mask(LinearGradient(colors: [.clear, .black, .black], startPoint: .top, endPoint: .bottom))
                        .position(x: S * 0.5, y: (top - S * 0.08) / 2)
                    Image(uiImage: holder).resizable().widgetAccentedRenderingMode(.fullColor).frame(width: S, height: S)
                    HStack(spacing: 2) {
                        if charging { Image(systemName: "bolt.fill").font(.system(size: S * 0.07, weight: .bold)) }
                        Text(level == nil ? "--" : "\(Int((lv * 100).rounded()))%").font(.system(size: S * 0.11, weight: .heavy, design: theme.fontDesign)).monospacedDigit()
                    }
                    .foregroundStyle(.white)
                    .photoLegible()
                    .position(x: S * 0.5, y: S * 0.92)
                }
                .frame(width: S, height: S)
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            PowerJarFace(theme: theme, level: level, charging: charging)
        }
    }
}

/// Fish tank (small widget): the theme's tank and stand (`_c33`), glass (`_c34`) and water mask (`_c35`).
/// The water holds a soft view of the theme photo, gravel and plants, bubbles and five fish that swim
/// a new path every few minutes. Feed them with a tap and they come up for the flakes.
struct FishTankFace: View {
    let theme: PlugdTheme
    var date: Date = .now
    var fedAt: Date? = nil

    /// Water box inside the 512 square (make_aquarium.py prints it).
    static let water = CGRect(x: 0.131, y: 0.275, width: 0.738, height: 0.42)
    private var fed: Bool { fedAt.map { date.timeIntervalSince($0) < 600 } ?? false }

    private static let sprites: [UIImage] = (0..<4).compactMap { Cutouts.shared("fish\($0)") }

    var body: some View {
        if let tank = Cutouts.image(theme, 33), let glass = Cutouts.image(theme, 34), let mask = Cutouts.image(theme, 35) {
            GeometryReader { g in
                let S = min(g.size.width, g.size.height)
                let w = Self.water
                let wr = CGRect(x: w.minX * S, y: w.minY * S, width: w.width * S, height: w.height * S)
                ZStack {
                    // The hood lamp lights the wall behind the tank.
                    Image(uiImage: mask).resizable().renderingMode(.template).foregroundStyle(Color(hex: "7FE3FF"))
                        .blur(radius: S * 0.07).opacity(0.35)
                    ZStack {
                        water(wr.size).frame(width: wr.width, height: wr.height).position(x: wr.midX, y: wr.midY)
                    }
                    .frame(width: S, height: S)
                    .mask(Image(uiImage: mask).resizable())
                    Image(uiImage: glass).resizable()
                    Image(uiImage: tank).resizable().widgetAccentedRenderingMode(.fullColor)
                }
                .frame(width: S, height: S)
                .scaleEffect(1.08)
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            SnowGlobeFace(theme: theme)
        }
    }

    private func water(_ sz: CGSize) -> some View {
        let t = date.timeIntervalSince1970 / 1200
        let hour = Calendar.current.component(.hour, from: date)
        return ZStack(alignment: .bottom) {
            // Back wall: the theme photo, soft and blue as if seen through water.
            if let ph = theme.widgetPhoto(hour) {
                Image(uiImage: ph).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill().frame(width: sz.width, height: sz.height).clipped()
                    .blur(radius: sz.width * 0.012)
            }
            LinearGradient(colors: [Color(hex: "1FA6C9").opacity(0.45), Color(hex: "0B4D6E").opacity(0.7)], startPoint: .top, endPoint: .bottom)
            // Light from the hood lamp falling through the water.
            HStack(spacing: sz.width * 0.12) {
                ForEach(0..<4, id: \.self) { i in
                    LinearGradient(colors: [.white.opacity(0.22), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(width: sz.width * (0.05 + 0.03 * Double(i % 2)))
                        .rotationEffect(.degrees(12))
                }
            }
            .frame(width: sz.width, height: sz.height * 1.2)
            if let floor = Cutouts.shared("tankfloor") {
                Image(uiImage: floor).resizable().widgetAccentedRenderingMode(.fullColor).frame(width: sz.width * 1.02, height: sz.width * 1.02 * 170 / 600)
            }
            // Live: bubbles rise and fish swim both ways all the time, animated by the system.
            LiveDrift(sprites: LiveParticles.bubbles, direction: .up, crossing: 5, size: 0.03...0.06,
                      lanes: [0.1, 0.13], perLane: 2, seed: 2, faceAlong: false)
                .frame(width: sz.width, height: sz.height)
            if !Self.sprites.isEmpty {
                LiveDrift(sprites: Self.sprites, direction: .right, crossing: 11, size: 0.17...0.24,
                          lanes: fed ? [0.18] : [0.3, 0.66], perLane: 1, seed: 0)
                    .frame(width: sz.width, height: sz.height)
                LiveDrift(sprites: Array(Self.sprites.reversed()), direction: .left, crossing: 15, size: 0.15...0.21,
                          lanes: fed ? [0.26] : [0.48], perLane: 1, seed: 3)
                    .frame(width: sz.width, height: sz.height)
            }
            if fed { flakes(sz) }
            // Water surface just under the hood.
            VStack(spacing: 0) {
                LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom).frame(height: sz.height * 0.05)
                Spacer()
            }
        }
        .frame(width: sz.width, height: sz.height)
    }

    private func fish(_ i: Int, _ sz: CGSize, t: Double) -> some View {
        let k = Double(i)
        let speed = 0.6 + 0.23 * k.truncatingRemainder(dividingBy: 3)
        let ph = t * speed + k * 0.29
        let x = 0.5 + 0.36 * sin(ph * 2 * .pi)
        let left = cos(ph * 2 * .pi) < 0
        let baseY = fed ? 0.2 + 0.05 * k.truncatingRemainder(dividingBy: 3) : 0.22 + 0.13 * k.truncatingRemainder(dividingBy: 4)
        let y = baseY + 0.04 * sin(ph * 5 + k)
        let size = sz.width * (0.17 + 0.03 * (k.truncatingRemainder(dividingBy: 2)))
        return Group {
            if !Self.sprites.isEmpty {
                Image(uiImage: Self.sprites[i % Self.sprites.count]).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit()
                    .frame(width: size)
                    .scaleEffect(x: left ? -1 : 1, y: 1)
                    .rotationEffect(.degrees(4 * sin(ph * 3)))
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 2)
                    .position(x: sz.width * x, y: sz.height * y)
            }
        }
    }

    private func bubbles(_ sz: CGSize, t: Double) -> some View {
        Canvas { ctx, size in
            for j in 0..<9 {
                let q = Double(j)
                let ph = (t * 6 + q / 9).truncatingRemainder(dividingBy: 1)
                let y = size.height * (0.92 - 0.88 * ph)
                let x = size.width * (0.12 + 0.02 * sin(q * 2.3 + t * 40))
                let r = size.width * (0.008 + 0.006 * ph)
                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                ctx.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.75)), lineWidth: max(0.6, r * 0.3))
                ctx.fill(Path(ellipseIn: rect.insetBy(dx: r * 0.5, dy: r * 0.5).offsetBy(dx: -r * 0.3, dy: -r * 0.3)), with: .color(.white.opacity(0.6)))
            }
        }
        .frame(width: sz.width, height: sz.height)
    }

    private func flakes(_ sz: CGSize) -> some View {
        Canvas { ctx, size in
            for j in 0..<16 {
                let q = Double(j)
                let x = size.width * (0.3 + 0.4 * (q * 0.618).truncatingRemainder(dividingBy: 1))
                let y = size.height * (0.06 + 0.1 * (q * 0.37).truncatingRemainder(dividingBy: 1))
                let colors: [Color] = [Color(hex: "E85A2A"), Color(hex: "F2C14E"), Color(hex: "7BB661")]
                ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: 3, height: 2), cornerRadius: 0.6), with: .color(colors[j % 3]))
            }
        }
        .frame(width: sz.width, height: sz.height)
    }
}

/// Advent calendar (medium widget): a framed card in the theme's colour (`_c29`) with twelve big doors, the half
/// of December you are in (1-12, then 13-24). Shut doors show only their number. An opened door folds back on its
/// left hinge and shows one of the theme's photos, so photos appear only where you have opened a door. Today's
/// door glows until you tap it open.
struct AdventFace: View {
    let theme: PlugdTheme
    var date: Date = .now
    /// Today's door was tapped open.
    var openedToday = false

    /// December day, or nil outside December.
    private var day: Int? {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        return c.month == 12 ? c.day : nil
    }
    /// Doors up to this number are open.
    var openUpTo: Int {
        guard let d = day else { return 0 }
        if d > 24 { return 24 }
        return openedToday ? d : d - 1
    }
    var today: Int? {
        guard let d = day, d <= 24, !openedToday else { return nil }
        return d
    }
    /// The first door on the board: 1 until the 12th, then 13.
    var first: Int { (day ?? 1) <= 12 ? 1 : 13 }

    var body: some View {
        if let board = Cutouts.image(theme, 29) {
            GeometryReader { g in
                let W = g.size.width, H = g.size.height
                ZStack(alignment: .topLeading) {
                    Image(uiImage: board).resizable().widgetAccentedRenderingMode(.fullColor).frame(width: W, height: H)
                    ForEach(0..<12, id: \.self) { i in
                        let r = cell(i, W, H), n = first + i
                        if n <= openUpTo {
                            open(n, r)
                        } else {
                            Text("\(n)")
                                .font(.system(size: r.height * 0.42, weight: .bold, design: .serif))
                                .foregroundStyle(Color(hex: "FAF0DC"))
                                .shadow(color: .black.opacity(0.45), radius: 2, x: 1, y: 2)
                                .frame(width: r.width, height: r.height)
                                .offset(x: r.minX, y: r.minY)
                        }
                        if n == today {
                            RoundedRectangle(cornerRadius: r.height * 0.06).strokeBorder(Color(hex: "FFD873"), lineWidth: max(1.5, H * 0.012))
                                .shadow(color: Color(hex: "FFC83D"), radius: 4).shadow(color: Color(hex: "FFC83D").opacity(0.7), radius: 9)
                                .frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
                            // Live: a spark runs round today's door, and a few glints float up from it.
                            let d = hypot(r.width, r.height)
                            ZStack {
                                AngularGradient(colors: [.clear, .clear, .clear, Color(hex: "FFF3C4"), .white, .clear], center: .center)
                                    .frame(width: d, height: d)
                                    .liveRotation(.seconds(2.4))
                                    .frame(width: r.width, height: r.height)
                                    .mask(RoundedRectangle(cornerRadius: r.height * 0.06).strokeBorder(lineWidth: max(2, H * 0.016)))
                                    .blendMode(.plusLighter)
                                LiveDrift(sprites: LiveParticles.sparkles, direction: .up, crossing: 3, size: 0.08...0.13,
                                          lanes: [0.25, 0.55, 0.8], perLane: 1, seed: n, faceAlong: false, opacity: 0.8)
                            }
                            .frame(width: r.width, height: r.height)
                            .offset(x: r.minX, y: r.minY)
                            .allowsHitTesting(false)
                        }
                    }
                }
                .frame(width: W, height: H)
            }
        } else {
            DatePadFace(theme: theme, date: date)
        }
    }

    /// Same 6 x 2 grid as tools/arttiles/make_advent.py (1024 x 480 board, 38 margin, 12 gap).
    private func cell(_ i: Int, _ W: CGFloat, _ H: CGFloat) -> CGRect {
        let sx = W / 1024, sy = H / 480
        let cw = (1024 - 76) / 6.0, ch = (480 - 76) / 2.0
        let c = Double(i % 6), r = Double(i / 6)
        return CGRect(x: (38 + c * cw + 6) * sx, y: (38 + r * ch + 6) * sy, width: (cw - 12) * sx, height: (ch - 12) * sy)
    }

    /// The opened hole with one whole photo, a shadow inside the cut, and the door folded open on its left hinge.
    private func open(_ n: Int, _ r: CGRect) -> some View {
        ZStack(alignment: .topLeading) {
            // A theme has 3 widget photos and a board shows 12 doors: each photo comes back as a different
            // close-up (whole, then three corners), so no two open doors on a board look the same.
            let pass = (n / max(1, theme.widgetPhotos.count)) % 4
            let zoom: CGFloat = pass == 0 ? 1 : 1.9
            let corner: Alignment = [.center, .topLeading, .bottomTrailing, .topTrailing][pass]
            Group {
                if let ph = theme.widgetPhoto(n) {
                    Image(uiImage: ph).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
                        .frame(width: r.width * zoom, height: r.height * zoom).clipped()
                } else { theme.accent }
            }
            .frame(width: r.width, height: r.height, alignment: corner).clipped()
            .overlay(LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .leading, endPoint: .init(x: 0.3, y: 0.5)))
            .clipShape(RoundedRectangle(cornerRadius: r.height * 0.05))
            // The door: card back swung out about 70 degrees.
            LinearGradient(colors: [Color(hex: "F4EBDC"), Color(hex: "D9CBB3")], startPoint: .leading, endPoint: .trailing)
                .frame(width: r.width, height: r.height)
                .rotation3DEffect(.degrees(-74), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.5)
                .shadow(color: .black.opacity(0.35), radius: 2, x: -2, y: 1)
        }
        .frame(width: r.width, height: r.height)
        .offset(x: r.minX, y: r.minY)
    }
}

/// Retro handheld console (small widget): moulded shell in the theme's colours (`_c30`), screen glass (`_c31`),
/// screen mask (`_c32`). The screen plays the theme's photo as chunky pixel art with a game HUD on top: one
/// heart per 20% of battery. Taps load the next level (next photo).
struct HandheldFace: View {
    let theme: PlugdTheme
    var date: Date = .now
    var taps = 0
    /// Battery 0...1, or nil when unknown.
    var level: Double? = nil
    // Screen box in the art (fractions of the 512 square), from make_handheld.py.
    let x0 = 0.3379, y0 = 0.1777, x1 = 0.6621, y1 = 0.4824

    var body: some View {
        if let shell = Cutouts.image(theme, 30), let glass = Cutouts.image(theme, 31), let mask = Cutouts.image(theme, 32) {
            GeometryReader { g in
                let S = min(g.size.width, g.size.height)
                let w = S * (x1 - x0), h = S * (y1 - y0)
                let hour = Calendar.current.component(.hour, from: date)
                ZStack(alignment: .topLeading) {
                    ZStack(alignment: .topLeading) {
                        Group {
                            if let ph = theme.widgetPhoto(hour + taps), let px = Self.pixelate(ph, 52, 46) {
                                Image(uiImage: px).resizable().interpolation(.none).widgetAccentedRenderingMode(.fullColor)
                            } else { theme.accent }
                        }
                        .frame(width: w, height: h).clipped()
                        // live: a row of 8-bit coins scrolls past like a side-scroller level
                        LiveDrift(sprites: LiveParticles.coins, direction: .left, crossing: 4.5, size: 0.16...0.16,
                                  lanes: [0.74], perLane: 3, seed: 7, faceAlong: false)
                            .frame(width: w, height: h)
                        hud(w, h)
                    }
                    .offset(x: S * x0, y: S * y0)
                    .frame(width: S, height: S, alignment: .topLeading)
                    .mask(Image(uiImage: mask).resizable())
                    Image(uiImage: glass).resizable()
                    Image(uiImage: shell).resizable().widgetAccentedRenderingMode(.fullColor)
                }
                .frame(width: S, height: S)
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            CorkBoardFace(theme: theme)
        }
    }

    private func hud(_ w: CGFloat, _ h: CGFloat) -> some View {
        let hearts = level.map { max(1, Int(($0 * 5).rounded(.up))) } ?? 3
        return HStack(spacing: w * 0.012) {
            ForEach(0..<5, id: \.self) { i in
                Image(systemName: i < hearts ? "heart.fill" : "heart")
                    .font(.system(size: h * 0.1, weight: .black))
                    .foregroundStyle(i < hearts ? Color(hex: "FF3B4E") : .white.opacity(0.7))
                    .shadow(color: .black, radius: 0, x: 1, y: 1)
            }
        }
        .padding(w * 0.04)
    }

    /// Shrink a photo to a few dozen pixels so it draws as crisp pixel art when scaled back up.
    static func pixelate(_ img: UIImage, _ w: Int, _ h: Int) -> UIImage? {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let size = CGSize(width: w, height: h)
        let k = max(size.width / img.size.width, size.height / img.size.height)
        let d = CGSize(width: img.size.width * k, height: img.size.height * k)
        return UIGraphicsImageRenderer(size: size, format: f).image { _ in
            img.draw(in: CGRect(x: (size.width - d.width) / 2, y: (size.height - d.height) / 2, width: d.width, height: d.height))
        }
    }
}

/// What the sky is doing, from a WMO weather code (Open-Meteo).
enum Sky: String, Codable {
    case clear, cloudy, fog, rain, snow, storm
    init(code: Int) {
        switch code {
        case 0, 1: self = .clear
        case 2, 3: self = .cloudy
        case 45, 48: self = .fog
        case 71...77, 85, 86: self = .snow
        case 95...99: self = .storm
        case 51...67, 80...82: self = .rain
        default: self = .cloudy
        }
    }
    var symbol: String {
        switch self {
        case .clear: return "sun.max.fill"
        case .cloudy: return "cloud.fill"
        case .fog: return "cloud.fog.fill"
        case .rain: return "cloud.rain.fill"
        case .snow: return "snowflake"
        case .storm: return "cloud.bolt.rain.fill"
        }
    }
}

/// One day of forecast for the medium weather window.
struct DayCast: Codable, Hashable {
    let day: Date
    let sky: Sky
    let hi: Int
    let lo: Int
}

/// Medium weather window: the window on the left, and the next days written on a sticky note (`_c13`) beside it.
struct WeatherWindowWideFace: View {
    let theme: PlugdTheme
    var temp: Int? = 72
    var sky: Sky = .clear
    var isDay = true
    var days: [DayCast] = DayCast.sample
    var date: Date = .now
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            HStack(spacing: 0) {
                WeatherWindowFace(theme: theme, temp: temp, sky: sky, isDay: isDay, date: date).frame(width: h, height: h)
                ZStack {
                    if let note = Cutouts.image(theme, 13) {
                        Image(uiImage: note).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit()
                    }
                    VStack(alignment: .leading, spacing: h * 0.025) {
                        ForEach(days.prefix(4), id: \.self) { d in
                            HStack(spacing: h * 0.03) {
                                Text(d.day.formatted(.dateTime.weekday(.abbreviated)).lowercased())
                                    .frame(width: h * 0.2, alignment: .leading)
                                Image(systemName: d.sky.symbol).symbolRenderingMode(.multicolor).frame(width: h * 0.1)
                                Text("\(d.hi)°").monospacedDigit()
                                Text("\(d.lo)°").monospacedDigit().opacity(0.55)
                            }
                        }
                        if days.isEmpty { Text("set your city").opacity(0.6) }
                    }
                    .font(.custom("Noteworthy-Bold", size: h * 0.076))
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .foregroundStyle(Cutouts.image(theme, 13) == nil ? Color.white : Color(red: 0.2, green: 0.18, blue: 0.24))
                    .frame(maxWidth: h * 0.82)
                    .rotationEffect(.degrees(-3))
                    .offset(y: h * 0.03)
                }
                .frame(width: max(0, g.size.width - h), height: h)
            }
        }
    }
}

extension DayCast {
    static var sample: [DayCast] {
        let cal = Calendar.current
        let raw: [(Sky, Int, Int)] = [(.snow, 31, 22), (.cloudy, 34, 25), (.clear, 38, 27), (.rain, 41, 33)]
        return raw.enumerated().map { i, v in
            DayCast(day: cal.date(byAdding: .day, value: i, to: .now) ?? .now, sky: v.0, hi: v.1, lo: v.2)
        }
    }
}

/// Weather window (small widget): baked `_c17` painted window with clear panes, a theme photo seen through it
/// (masked by `_c19`), the real weather drawn on the glass (rain, snow, fog, sun or night), the pane glass
/// `_c18` on top, and the temperature on a little tag on the sill.
struct WeatherWindowFace: View {
    let theme: PlugdTheme
    var temp: Int? = 72
    var sky: Sky = .clear
    var isDay = true
    var date: Date = .now
    var body: some View {
        if let frame = Cutouts.image(theme, 17), let glass = Cutouts.image(theme, 18), let mask = Cutouts.image(theme, 19) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                let pane = CGRect(x: s * 0.236, y: s * 0.144, width: s * 0.526, height: s * 0.665)
                ZStack(alignment: .topLeading) {
                    ZStack {
                        Group {
                            if let ph = theme.widgetPhoto(Int(date.timeIntervalSince1970 / 10800)) {
                                Image(uiImage: ph).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
                            } else { ThemeArt(theme: theme, variant: 1) }
                        }
                        .frame(width: pane.width, height: pane.height).clipped()
                        .saturation(sky == .clear ? 1.05 : sky == .snow ? 0.7 : 0.6)
                        .brightness(isDay ? (sky == .storm ? -0.12 : 0) : -0.28)
                        SkyLayer(sky: sky, isDay: isDay).frame(width: pane.width, height: pane.height)
                        LiveSky(sky: sky).frame(width: pane.width, height: pane.height)
                    }
                    .offset(x: pane.minX, y: pane.minY)
                    .frame(width: s, height: s, alignment: .topLeading)
                    .mask(Image(uiImage: mask).resizable().frame(width: s, height: s))
                    Image(uiImage: glass).resizable().widgetAccentedRenderingMode(.fullColor).frame(width: s, height: s)
                    Image(uiImage: frame).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).frame(width: s, height: s)
                    HStack(spacing: s * 0.018) {
                        Image(systemName: sky == .clear && !isDay ? "moon.stars.fill" : sky.symbol).symbolRenderingMode(.multicolor)
                        Text(temp.map { "\($0)°" } ?? "--°").font(.system(size: s * 0.085, weight: .heavy, design: .rounded)).monospacedDigit()
                    }
                    .font(.system(size: s * 0.07))
                    .foregroundStyle(Color(red: 0.18, green: 0.16, blue: 0.2))
                    .padding(.horizontal, s * 0.035).padding(.vertical, s * 0.012)
                    .background(Color(red: 0.98, green: 0.96, blue: 0.9), in: RoundedRectangle(cornerRadius: s * 0.02))
                    .shadow(color: .black.opacity(0.35), radius: s * 0.012, y: s * 0.006)
                    .rotationEffect(.degrees(-4))
                    .position(x: s * 0.5, y: s * 0.905)
                }
                .frame(width: s, height: s)
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            PhotoStackFace(theme: theme, date: date)
        }
    }
}

/// Weather painted on the glass. Fixed seeds, so a widget snapshot looks the same every time it draws.
/// The moving part of the weather in the window: rain and snow fall, clouds and fog drift past.
private struct LiveSky: View {
    let sky: Sky
    var body: some View {
        switch sky {
        case .rain, .storm:
            LiveDrift(sprites: LiveParticles.rain, direction: .down, crossing: sky == .storm ? 0.8 : 1.2, size: 0.14...0.22,
                      lanes: [0.06, 0.19, 0.32, 0.45, 0.58, 0.71, 0.84, 0.96], perLane: 2, seed: 1, faceAlong: false, opacity: 0.85)
        case .snow:
            LiveDrift(sprites: LiveParticles.snow, direction: .down, crossing: 7, size: 0.04...0.07,
                      lanes: [0.1, 0.27, 0.44, 0.61, 0.78, 0.92], perLane: 2, seed: 2, faceAlong: false)
        case .cloudy, .fog:
            LiveDrift(sprites: LiveParticles.cloud, direction: .right, crossing: 30, size: 0.7...0.95,
                      lanes: [0.1, 0.32], perLane: 1, seed: 3, faceAlong: false, opacity: sky == .fog ? 0.55 : 0.75)
        case .clear:
            Color.clear
        }
    }
}

private struct SkyLayer: View {
    let sky: Sky
    let isDay: Bool
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            func r(_ i: Int, _ k: Int) -> CGFloat { CGFloat((i &* 7919 &+ k &* 104_729) % 1000) / 1000 }
            switch sky {
            case .clear:
                if isDay {
                    let c = CGPoint(x: w * 0.85, y: h * 0.08)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - w, y: c.y - w, width: w * 2, height: w * 2)),
                             with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.9, blue: 0.6).opacity(0.55), .clear]), center: c, startRadius: 0, endRadius: w * 0.9))
                } else {
                    for i in 0..<26 {
                        let p = CGPoint(x: r(i, 1) * w, y: r(i, 2) * h * 0.55); let d = 0.8 + r(i, 3) * 1.6
                        ctx.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: d, height: d)), with: .color(.white.opacity(0.5 + 0.5 * Double(r(i, 4)))))
                    }
                }
            case .cloudy:
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [Color.gray.opacity(0.45), .clear]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.7)))
            case .fog:
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [Color.white.opacity(0.35), Color.white.opacity(0.6)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            case .rain, .storm:
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.1, green: 0.14, blue: 0.2).opacity(0.25)))
                if sky == .storm {
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [Color.white.opacity(0.35), .clear]), center: CGPoint(x: w * 0.3, y: 0), startRadius: 0, endRadius: h * 0.8))
                }
                for i in 0..<70 {
                    let x = r(i, 1) * w * 1.2 - w * 0.1, y = r(i, 2) * h, l = h * (0.04 + 0.05 * r(i, 3))
                    var p = Path(); p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x - l * 0.25, y: y + l))
                    ctx.stroke(p, with: .color(.white.opacity(0.25 + 0.3 * Double(r(i, 4)))), lineWidth: 0.8)
                }
                for i in 0..<16 {
                    let p = CGPoint(x: r(i, 5) * w, y: r(i, 6) * h); let d = 2 + r(i, 7) * 4
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: d, height: d * 1.2)), with: .color(.white.opacity(0.35)))
                }
            case .snow:
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(0.12)))
                for i in 0..<60 {
                    let p = CGPoint(x: r(i, 1) * w, y: r(i, 2) * h); let d = 1.5 + r(i, 3) * 3.5
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: d, height: d)), with: .color(.white.opacity(0.6 + 0.4 * Double(r(i, 4)))))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Checklist notepad (small widget): baked `_c20` spiral page; up to five to-dos written on its rules, each
/// with a tick box. `done` says which are ticked; `row` makes each row (the widget wraps it in a tap button).
struct ChecklistFace<Row: View>: View {
    let theme: PlugdTheme
    var items: [String] = ["drink water", "gym", "text mom", "homework"]
    var done: Set<String> = ["drink water"]
    var row: (String, AnyView) -> Row
    var body: some View {
        if let img = Cutouts.image(theme, 20) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                ZStack(alignment: .topLeading) {
                    Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).frame(width: s, height: s)
                    ForEach(Array(items.prefix(5).enumerated()), id: \.offset) { i, item in
                        let ticked = done.contains(item)
                        row(item, AnyView(
                            HStack(spacing: s * 0.022) {
                                Image(systemName: ticked ? "checkmark.square.fill" : "square")
                                    .font(.system(size: s * 0.06, weight: .semibold))
                                    .foregroundStyle(ticked ? theme.accent : Color(red: 0.25, green: 0.24, blue: 0.3))
                                Text(item)
                                    .font(.custom("Noteworthy-Bold", size: s * 0.066))
                                    .strikethrough(ticked, color: Color(red: 0.3, green: 0.28, blue: 0.34))
                                    .foregroundStyle(Color(red: 0.2, green: 0.18, blue: 0.24).opacity(ticked ? 0.5 : 1))
                                    .lineLimit(1).minimumScaleFactor(0.6)
                                Spacer(minLength: 0)
                            }
                            .frame(width: s * 0.66, height: s * 0.1)
                            .contentShape(Rectangle())
                        ))
                        .offset(x: s * 0.228, y: s * ((160 + 62 * Double(i)) / 512 - 0.098))
                    }
                }
                .frame(width: s, height: s)
                .rotationEffect(.degrees(-2))
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            StickyNoteFace(theme: theme, text: items.joined(separator: "\n"))
        }
    }
}

extension ChecklistFace where Row == AnyView {
    /// Static preview (app gallery): rows are not tappable.
    init(theme: PlugdTheme, items: [String] = ["drink water", "gym", "text mom", "homework"], done: Set<String> = ["drink water"]) {
        self.init(theme: theme, items: items, done: done, row: { _, v in v })
    }
}

/// Sticky note (small widget): baked `_c13` paper note with washi tape; the user's own text written on it.
struct StickyNoteFace: View {
    let theme: PlugdTheme
    var text: String = ""
    var body: some View {
        let shown = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "drink water\nyou got this" : text
        if let img = Cutouts.image(theme, 13) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                ZStack {
                    Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor)
                        .frame(width: s, height: s)
                    Text(shown)
                        .font(.custom("Noteworthy-Bold", size: s * 0.105))
                        .foregroundStyle(Color(red: 0.2, green: 0.18, blue: 0.22))
                        .multilineTextAlignment(.center)
                        .lineLimit(5).minimumScaleFactor(0.5)
                        .frame(width: s * 0.62, height: s * 0.56)
                        .rotationEffect(.degrees(-3))
                        .offset(y: s * 0.03)
                }
                .frame(width: s, height: s)
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            Text(shown).font(.custom("Noteworthy-Bold", size: 18)).padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(theme.c1)
        }
    }
}

/// Floating wall shelf with the theme's two objects standing on it (Resources/Cutouts/<theme>_c4.webp).
struct ShelfFace: View {
    let theme: PlugdTheme
    var body: some View {
        if let img = Cutouts.image(theme, 4) {
            Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            DrawnShelf(theme: theme)
        }
    }
}

/// The shelf drawn live, for themes without baked shelf art (themes made in the app): a wood plank on two brackets
/// with the theme's objects standing on it and soft contact shadows.
struct DrawnShelf: View {
    let theme: PlugdTheme
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let plankY = h * 0.80, plankH = h * 0.07
            let objs = [1, 3, 2].compactMap { Cutouts.trimmed(theme, $0) }.prefix(2)
            let wood = Color(red: 0.55, green: 0.36, blue: 0.22)
            ZStack(alignment: .topLeading) {
                Rectangle().fill(.black.opacity(0.35)).frame(width: w * 0.86, height: h * 0.10).blur(radius: 10)
                    .position(x: w / 2, y: plankY + plankH * 1.6)
                ForEach([0.22, 0.74], id: \.self) { fx in
                    UnevenRoundedRectangle(bottomLeadingRadius: 3, bottomTrailingRadius: 14)
                        .fill(LinearGradient(colors: [Color(white: 0.3), Color(white: 0.12)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: w * 0.03, height: h * 0.13).position(x: w * fx, y: plankY + plankH + h * 0.06)
                }
                HStack(alignment: .bottom, spacing: w * 0.04) {
                    ForEach(Array(objs.enumerated()), id: \.offset) { i, img in
                        ShelfObject(img: img, maxW: w * 0.38, maxH: (plankY - h * 0.04) * (i == 0 ? 1.0 : 0.86), shadowH: h * 0.04)
                    }
                }
                .frame(width: w, height: plankY + h * 0.01, alignment: .bottom)
                VStack(spacing: 0) {
                    Rectangle().fill(LinearGradient(colors: [wood.opacity(0.9), wood], startPoint: .top, endPoint: .bottom)).frame(height: plankH * 0.6)
                    Rectangle().fill(LinearGradient(colors: [Color(red: 0.62, green: 0.42, blue: 0.27), Color(red: 0.36, green: 0.22, blue: 0.13)], startPoint: .top, endPoint: .bottom))
                        .frame(height: plankH)
                }
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .frame(width: w * 0.88).position(x: w / 2, y: plankY + plankH * 0.5)
            }
        }
    }
}

private struct ShelfObject: View {
    let img: UIImage
    let maxW: CGFloat
    let maxH: CGFloat
    let shadowH: CGFloat
    var body: some View {
        Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
            .frame(maxWidth: maxW, maxHeight: maxH)
            .background(alignment: .bottom) {
                Ellipse().fill(.black.opacity(0.45)).frame(height: shadowH).blur(radius: 4).offset(y: shadowH * 0.375)
            }
    }
}

/// Tear-off desk calendar: real paper pad with the theme's photo printed as the header (baked `_c5`),
/// or drawn live for themes made in the app. Month, day and weekday are written on it live.
struct DatePadFace: View {
    let theme: PlugdTheme
    let date: Date
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                if let img = Cutouts.image(theme, 5) {
                    Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
                } else {
                    DrawnPad(theme: theme, side: s)
                }
                Text(date, format: .dateTime.month(.wide))
                    .textCase(.uppercase)
                    .font(.system(size: s * 0.072, weight: .heavy, design: theme.fontDesign))
                    .tracking(s * 0.006)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 3, y: 1)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .frame(width: s * 0.7)
                    .position(x: s / 2, y: s * 0.236)
                Text(date, format: .dateTime.day())
                    .font(.system(size: s * 0.28, weight: .heavy, design: theme.fontDesign))
                    .foregroundStyle(Color(red: 0.15, green: 0.13, blue: 0.12))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .position(x: s / 2, y: s * 0.64)
                // Weekday sits above the big day, not as a small line under it.
                Text(date, format: .dateTime.weekday(.wide))
                    .textCase(.uppercase)
                    .font(.system(size: s * 0.05, weight: .bold, design: theme.fontDesign))
                    .tracking(s * 0.004)
                    .foregroundStyle(Color(red: 0.62, green: 0.16, blue: 0.16))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .position(x: s / 2, y: s * 0.43)
            }
            .frame(width: s, height: s)
            .position(x: g.size.width / 2, y: g.size.height / 2)
        }
    }
}

/// The same pad drawn in SwiftUI (custom themes): paper stack, photo header, colour rule and binder rings.
private struct DrawnPad: View {
    let theme: PlugdTheme
    let side: CGFloat
    var body: some View {
        let s = side
        let pw = s * 0.78, ph = s * 0.84, top = s * 0.11
        let paper = Color(red: 0.98, green: 0.97, blue: 0.94)
        ZStack(alignment: .top) {
            ForEach([3, 2, 1], id: \.self) { k in
                RoundedRectangle(cornerRadius: s * 0.022).fill(Color(white: 0.92 - Double(k) * 0.03))
                    .frame(width: pw, height: ph).offset(y: top + CGFloat(k) * s * 0.005)
            }
            VStack(spacing: 0) {
                Group {
                    if let img = theme.widgetPhoto(0) { Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill() }
                    else { ThemeArt(theme: theme, variant: 2) }
                }
                .frame(width: pw, height: ph * 0.30).clipped()
                .overlay(Color.black.opacity(0.25))
                Rectangle().fill(theme.accent).frame(height: s * 0.01)
                paper
            }
            .frame(width: pw, height: ph)
            .clipShape(RoundedRectangle(cornerRadius: s * 0.022))
            .shadow(color: .black.opacity(0.35), radius: s * 0.025, y: s * 0.02)
            .offset(y: top)
            HStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { _ in
                    Spacer(minLength: 0)
                    ZStack(alignment: .bottom) {
                        Circle().fill(Color(white: 0.12)).frame(width: s * 0.028).offset(y: s * 0.014)
                        Capsule().stroke(LinearGradient(colors: [.white, Color(white: 0.55), .white.opacity(0.8)], startPoint: .leading, endPoint: .trailing),
                                         lineWidth: s * 0.011)
                            .frame(width: s * 0.03, height: s * 0.07)
                            .mask(Rectangle().frame(height: s * 0.06).offset(y: -s * 0.01))
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(width: pw * 0.8)
            .offset(y: top - s * 0.04)
        }
        .frame(width: s, height: s, alignment: .top)
    }
}

/// Twin-bell alarm clock: baked body with the theme photo as its dial (`_c6`), hands drawn live.
/// Falls back to the photo clock face for themes made in the app.
struct AlarmClockFace: View {
    let theme: PlugdTheme
    let date: Date
    var body: some View {
        if let img = Cutouts.image(theme, 6) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                let r = s * 0.255
                ZStack {
                    Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
                    ZStack {
                        // Live hands: the system turns them, so the clock is always right and the second hand sweeps.
                        #if LIVE_CLOCK
                        hand(len: r * 0.52, w: r * 0.09).liveRotation(.hourHand)
                        hand(len: r * 0.76, w: r * 0.055).liveRotation(.minuteHand)
                        ZStack {
                            Capsule().fill(theme.accent).frame(width: r * 0.025, height: r * 1.08).offset(y: -r * 0.3)
                            Circle().fill(theme.accent).frame(width: r * 0.07).offset(y: -r * 0.62)
                        }
                        .shadow(color: .black.opacity(0.45), radius: 1.5, y: 1)
                        .liveRotation(.secondHand)
                        #else
                        TickHand(kind: .hour, size: r * 2.08, date: date).shadow(color: .black.opacity(0.55), radius: 2, y: 1)
                        TickHand(kind: .minute, size: r * 2.11, date: date).shadow(color: .black.opacity(0.55), radius: 2, y: 1)
                        TickHand(kind: .second, size: r * 2.33, color: theme.accent, date: date).shadow(color: .black.opacity(0.45), radius: 1.5, y: 1)
                        #endif
                        Circle().fill(theme.accent).frame(width: r * 0.13)
                            .overlay(Circle().fill(.white).frame(width: r * 0.05))
                    }
                    .frame(width: r * 2, height: r * 2)
                    .position(x: s / 2, y: s * 0.57)
                }
                .frame(width: s, height: s)
                .position(x: g.size.width / 2, y: g.size.height / 2)
            }
        } else {
            ClockFace(theme: theme, date: date)
        }
    }

    private func hand(len: CGFloat, w: CGFloat) -> some View {
        Capsule().fill(.white)
            .frame(width: w, height: len)
            .shadow(color: .black.opacity(0.55), radius: 2, y: 1)
            .offset(y: -len / 2 + w / 2)
    }
}

/// Cork board (large widget): baked `_c7`, or a pile of the theme's photos for themes made in the app.
struct CorkBoardFace: View {
    let theme: PlugdTheme
    var body: some View {
        if let img = Cutouts.image(theme, 7) {
            Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            PhotoStackFace(theme: theme, date: .now)
        }
    }
}

/// Photo garland (medium widget): baked `_c8`, the theme's photos as instant prints pegged to a string of tiny lights.
struct GarlandFace: View {
    let theme: PlugdTheme
    /// The bulbs baked into `_c8`, as fractions of the 1024 x 480 picture (same sag curve as make_garland.py).
    static let bulbs: [CGPoint] = [0.07, 0.29, 0.39, 0.61, 0.71, 0.93].map { x in
        let u = x * 2 - 1
        return CGPoint(x: x, y: (44 + 56 * (1 - u * u) + 10) / 480)
    }
    var body: some View {
        if let img = Cutouts.image(theme, 8) {
            Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
                .overlay {
                    // Live twinkle: a little star of light turns on each bulb, each at its own pace.
                    GeometryReader { g in
                        ForEach(Array(Self.bulbs.enumerated()), id: \.offset) { i, b in
                            glint(g.size.height, i).position(x: g.size.width * b.x, y: g.size.height * b.y)
                        }
                    }
                    .allowsHitTesting(false)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            PhotoStackFace(theme: theme, date: .now)
        }
    }
}

extension GarlandFace {
    fileprivate func glint(_ h: CGFloat, _ i: Int) -> some View {
        let arm = h * (i % 2 == 0 ? 0.11 : 0.085)
        let ray = LinearGradient(colors: [.clear, .white.opacity(0.95), .clear], startPoint: .top, endPoint: .bottom)
        return ZStack {
            Capsule().fill(ray).frame(width: h * 0.007, height: arm)
            Capsule().fill(ray).frame(width: h * 0.005, height: arm * 0.55).rotationEffect(.degrees(90))
            Capsule().fill(ray).frame(width: h * 0.004, height: arm * 0.4).rotationEffect(.degrees(45)).opacity(0.7)
        }
        .shadow(color: theme.accent.opacity(0.8), radius: h * 0.01)
        .liveRotation(.seconds([3.2, 4.6, 2.7, 5.1, 3.8, 4.1][i % 6]))
    }
}

/// Record player (medium widget): baked `_c9`, a wooden turntable with the theme photo as the record label and its album sleeve.
struct RecordPlayerFace: View {
    let theme: PlugdTheme
    var body: some View {
        if let base = Cutouts.image(theme, 39), let rec = Cutouts.image(theme, 40), let top = Cutouts.image(theme, 41) {
            // Live: the record turns at 33 rpm under a still sheen and tonearm.
            ZStack {
                Image(uiImage: base).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
                Image(uiImage: rec).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
                    .liveRotation(.seconds(1.8), anchor: UnitPoint(x: 0.627, y: 0.5))
                Image(uiImage: top).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let img = Cutouts.image(theme, 9) {
            Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            PhotoStackFace(theme: theme, date: .now)
        }
    }
}
