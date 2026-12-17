import SwiftUI
import UIKit
import WidgetKit

/// Floating widget objects: frameless transparent art per theme (Resources/Cutouts/<theme>_c<n>.webp, made by tools/cutouts).
enum Cutouts {
    private static let cache = NSCache<NSString, UIImage>()
    static func image(_ theme: PlugdTheme, _ n: Int) -> UIImage? {
        let theme = theme.objectSource
        let k = "\(theme.id)_c\(n)" as NSString
        if let c = cache.object(forKey: k) { return c }
        let bundled = StockArt.bundle.url(forResource: k as String, withExtension: "webp", subdirectory: "Cutouts")
            .flatMap { UIImage(contentsOfFile: $0.path) }
        // Photo themes keep the objects lifted from their own pictures next to the photos.
        let mine = theme.isCustom ? UIImage(contentsOfFile: PhotoBank.folder.appendingPathComponent(ownName(theme.id, n)).path) : nil
        guard let img = bundled ?? mine else { return nil }
        cache.setObject(img, forKey: k); return img
    }

    static func ownName(_ id: String, _ n: Int) -> String { "\(id)_c\(n).png" }

    /// Drop cached objects for a theme whose own objects just changed.
    static func forget(_ id: String) {
        for n in 1...16 { for s in ["", "_t"] { cache.removeObject(forKey: "\(id)_c\(n)\(s)" as NSString) } }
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
        cache.setObject(out, forKey: k); return out
    }
}

/// Floating real-photo object for a theme (widget + in-app preview).
struct StickerFace: View {
    let theme: PlugdTheme
    /// 1 = floating object, 3 = pop-out frame (falls back to 1 when a theme has none).
    var variant: Int = 1
    var body: some View {
        if let img = Cutouts.image(theme, variant) ?? Cutouts.image(theme, 1) {
            Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high).scaledToFit()
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ThemeArt(theme: theme, variant: 1)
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
                .shadow(color: .black.opacity(0.6), radius: 3)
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
    // Inside of the jar body in the 512px art: rows 0.235 (just under the lid) to 0.897 (glass floor).
    private let top = 0.235, bottom = 0.897
    var body: some View {
        let lv = max(0, min(1, level ?? 0))
        if let empty = Cutouts.image(theme, 10), let full = Cutouts.image(theme, 11) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                let y = s * (bottom - (bottom - top) * lv)
                ZStack(alignment: .topLeading) {
                    Image(uiImage: empty).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high)
                        .frame(width: s, height: s)
                    Image(uiImage: full).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high)
                        .frame(width: s, height: s)
                        .mask(alignment: .top) { Rectangle().frame(width: s, height: s - y).offset(y: y) }
                    if lv > 0.01 && lv < 0.99 {
                        Capsule().fill(LinearGradient(colors: [.clear, theme.accent.opacity(0.9), .white.opacity(0.9), theme.accent.opacity(0.9), .clear],
                                                      startPoint: .leading, endPoint: .trailing))
                            .frame(width: s * 0.54, height: max(2, s * 0.012))
                            .blur(radius: s * 0.004)
                            .shadow(color: theme.accent.opacity(0.8), radius: s * 0.03)
                            .offset(x: s * 0.23, y: y - s * 0.006)
                    }
                    HStack(spacing: 2) {
                        if charging { Image(systemName: "bolt.fill").font(.system(size: s * 0.075, weight: .heavy)) }
                        Text(level == nil ? "--" : "\(Int((lv * 100).rounded()))%")
                            .font(.system(size: s * 0.12, weight: .heavy, design: theme.fontDesign)).monospacedDigit()
                    }
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.7), radius: 3)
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
    var body: some View {
        if let cam = Cutouts.image(theme, 12) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                let hour = Int(date.timeIntervalSince1970 / 3600)
                let pw = s * 0.48
                ZStack(alignment: .top) {
                    VStack(spacing: 0) {
                        Group {
                            if let ph = theme.widgetPhoto(hour) {
                                Image(uiImage: ph).resizable().scaledToFill()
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
                    Image(uiImage: cam).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high)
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

/// Retro TV (small widget): baked `_c14` cabinet with a see-through tube, a theme photo behind it masked by
/// `_c16`, and the tube glass `_c15` on top. The photo changes every hour, like flipping the channel.
struct RetroTVFace: View {
    let theme: PlugdTheme
    var date: Date = .now
    var body: some View {
        if let cab = Cutouts.image(theme, 14), let glass = Cutouts.image(theme, 15), let mask = Cutouts.image(theme, 16) {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                let hour = Int(date.timeIntervalSince1970 / 3600)
                ZStack(alignment: .topLeading) {
                    Group {
                        if let ph = theme.widgetPhoto(hour) {
                            Image(uiImage: ph).resizable().scaledToFill()
                        } else { ThemeArt(theme: theme, variant: 1) }
                    }
                    .frame(width: s * 0.54, height: s * 0.54)
                    .clipped()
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
                    Image(uiImage: cab).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high)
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
                    Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high)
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
            Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high).scaledToFit()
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
                        Image(uiImage: img).resizable().interpolation(.high).scaledToFit()
                            .frame(maxWidth: w * 0.38, maxHeight: (plankY - h * 0.04) * (i == 0 ? 1 : 0.86))
                            .background(alignment: .bottom) {
                                Ellipse().fill(.black.opacity(0.45)).frame(height: h * 0.04).blur(radius: 4).offset(y: h * 0.015)
                            }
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
                    Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high).scaledToFit()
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
                    .position(x: s / 2, y: s * 0.60)
                Text(date, format: .dateTime.weekday(.wide))
                    .textCase(.uppercase)
                    .font(.system(size: s * 0.05, weight: .bold, design: theme.fontDesign))
                    .tracking(s * 0.004)
                    .foregroundStyle(Color(red: 0.62, green: 0.16, blue: 0.16))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .position(x: s / 2, y: s * 0.80)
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
                    if let img = theme.widgetPhoto(0) { Image(uiImage: img).resizable().scaledToFill() }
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
                let cal = Calendar.current
                let m = Double(cal.component(.minute, from: date))
                let h = Double(cal.component(.hour, from: date) % 12) + m / 60
                let r = s * 0.255
                ZStack {
                    Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high).scaledToFit()
                    Group {
                        hand(len: r * 0.52, w: r * 0.09).rotationEffect(.degrees(h * 30))
                        hand(len: r * 0.76, w: r * 0.055).rotationEffect(.degrees(m * 6))
                        Circle().fill(theme.accent).frame(width: r * 0.13)
                            .overlay(Circle().fill(.white).frame(width: r * 0.05))
                    }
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
            Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high).scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            PhotoStackFace(theme: theme, date: .now)
        }
    }
}

/// Photo garland (medium widget): baked `_c8`, the theme's photos as instant prints pegged to a string of tiny lights.
struct GarlandFace: View {
    let theme: PlugdTheme
    var body: some View {
        if let img = Cutouts.image(theme, 8) {
            Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high).scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            PhotoStackFace(theme: theme, date: .now)
        }
    }
}

/// Record player (medium widget): baked `_c9`, a wooden turntable with the theme photo as the record label and its album sleeve.
struct RecordPlayerFace: View {
    let theme: PlugdTheme
    var body: some View {
        if let img = Cutouts.image(theme, 9) {
            Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high).scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            PhotoStackFace(theme: theme, date: .now)
        }
    }
}
