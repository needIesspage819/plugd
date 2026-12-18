import SwiftUI

/// The big animated charging art. One view per ChargeStyle.
struct ChargeAnimation: View {
    let style: ChargeStyle
    let theme: PlugdTheme
    let level: Double
    var compact = false
    /// Low Power Mode: 30 fps instead of 60.
    var lowPower = false

    var body: some View {
        TimelineView(.animation(minimumInterval: (compact || lowPower) ? 1 / 30 : 1 / 60)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            switch style {
            case .liquid: LiquidCharge(theme: theme, level: level, t: t)
            case .orb: OrbCharge(theme: theme, level: level, t: t)
            case .rings: RingsCharge(theme: theme, level: level, t: t)
            case .digits: DigitsCharge(theme: theme, level: level, t: t)
            case .bars: BarsCharge(theme: theme, level: level, t: t)
            case .object: ObjectCharge(theme: theme, level: level, t: t)
            case .develop: DevelopCharge(theme: theme, level: level, t: t)
            case .portal: PortalCharge(theme: theme, level: level, t: t)
            case .neon: NeonCharge(theme: theme, level: level, t: t)
            case .jar: JarCharge(theme: theme, level: level, t: t)
            case .tv: TVCharge(theme: theme, level: level, t: t)
            case .globe: GlobeCharge(theme: theme, level: level, t: t)
            case .lava: LavaCharge(theme: theme, level: level, t: t)
            case .candle: CandleCharge(theme: theme, level: level, t: t)
            case .aquarium: AquariumCharge(theme: theme, level: level, t: t)
            case .aurora: AuroraCharge(theme: theme, level: level, t: t)
            case .orbit: OrbitCharge(theme: theme, level: level, t: t)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Glass tank of the theme's colours: three swaying layers, light bands drifting through, a glowing
/// surface line and bubbles that wobble up to it. Goes calm and still-glossy at 100%.
private struct LiquidCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let tank = RoundedRectangle(cornerRadius: w * 0.22, style: .continuous)
            let lv = max(0, min(1, level))
            ZStack {
                tank.fill(LinearGradient(colors: [.white.opacity(0.08), .white.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                Canvas { ctx, size in
                    let calm: Double = lv >= 0.995 ? 0.3 : 1.0
                    let y0: CGFloat = size.height * CGFloat(1 - lv)
                    // Explicit CGFloat everywhere: mixed Double/CGFloat maths here is slow to type-check.
                    func surface(_ layer: Int) -> [CGPoint] {
                        let fl = CGFloat(layer)
                        let tt = CGFloat(t)
                        let amp: CGFloat = size.height * (0.014 + fl * 0.007) * CGFloat(calm)
                        let speed: CGFloat = 1.2 + fl * 0.45
                        return stride(from: CGFloat(0), through: size.width + 3, by: 3).map { (x: CGFloat) -> CGPoint in
                            let u: CGFloat = x / size.width
                            let a1: CGFloat = u * .pi * 2.4 + tt * speed + fl * 1.7
                            let a2: CGFloat = u * .pi * 5.4 - tt * speed * 0.6
                            let y: CGFloat = y0 + sin(a1) * amp + sin(a2) * amp * 0.35
                            return CGPoint(x: x, y: y)
                        }
                    }
                    func fillPath(_ pts: [CGPoint]) -> Path {
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: size.height))
                        // addLine per point: addLines would start a new subpath and cut a wedge out of the liquid.
                        for pt in pts { p.addLine(to: pt) }
                        p.addLine(to: CGPoint(x: size.width, y: size.height))
                        p.closeSubpath()
                        return p
                    }
                    let colors = [theme.c2, theme.c3, theme.accent]
                    var front: [CGPoint] = []
                    for layer in 0..<3 {
                        let pts = surface(layer)
                        front = pts
                        ctx.fill(fillPath(pts), with: .linearGradient(
                            Gradient(colors: [colors[layer].opacity(0.5 + 0.2 * Double(layer)), theme.c1.opacity(0.95)]),
                            startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: size.height)))
                    }
                    // Light bands drifting slowly through the liquid.
                    var light = ctx
                    light.clip(to: fillPath(front))
                    light.blendMode = .plusLighter
                    for k in 0..<4 {
                        let phase = CGFloat((t * 0.035 + Double(k) * 0.27).truncatingRemainder(dividingBy: 1))
                        let x: CGFloat = -size.width * 0.4 + phase * size.width * 1.8
                        let bw: CGFloat = size.width * (0.1 + 0.05 * CGFloat(k % 2))
                        var band = Path()
                        band.move(to: CGPoint(x: x, y: y0 - 10))
                        band.addLine(to: CGPoint(x: x + bw, y: y0 - 10))
                        band.addLine(to: CGPoint(x: x + bw - size.width * 0.35, y: size.height))
                        band.addLine(to: CGPoint(x: x - size.width * 0.35, y: size.height))
                        band.closeSubpath()
                        light.fill(band, with: .linearGradient(Gradient(colors: [.white.opacity(0.11), .white.opacity(0)]),
                                                               startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: size.height)))
                    }
                    // Glowing surface line.
                    if lv > 0.01 {
                        var line = Path()
                        line.addLines(front)
                        var glow = ctx
                        glow.blendMode = .plusLighter
                        glow.addFilter(.blur(radius: 6))
                        glow.stroke(line, with: .color(theme.accent.opacity(0.9)), lineWidth: 5)
                        ctx.stroke(line, with: .color(.white.opacity(0.75)), lineWidth: 1.4)
                    }
                    // Bubbles wobbling up from the floor, fading out as they reach the surface.
                    for i in 0..<16 {
                        let seed = Double(i) * 12.9898
                        let speed: Double = 0.06 + (cos(seed) * 0.5 + 0.5) * 0.1
                        let phase: Double = (t * speed * calm + Double(i) * 0.137).truncatingRemainder(dividingBy: 1)
                        let x: CGFloat = CGFloat(sin(seed) * 0.45 + 0.5) * size.width + CGFloat(sin(t * 2 + seed) * 4)
                        let y: CGFloat = size.height - CGFloat(phase) * (size.height - y0)
                        let r = CGFloat(1.5 + (sin(seed * 3) * 0.5 + 0.5) * 3.5)
                        let a: Double = 0.35 * sin(phase * .pi)
                        let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                        ctx.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(a)), lineWidth: 1)
                        ctx.fill(Path(ellipseIn: rect.insetBy(dx: r * 0.55, dy: r * 0.55).offsetBy(dx: -r * 0.3, dy: -r * 0.3)),
                                 with: .color(.white.opacity(a * 1.6)))
                    }
                }
                .clipShape(tank)
                // Glass: rim and a soft highlight down the left side.
                tank.strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.06), .white.opacity(0.18)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
                Capsule()
                    .fill(LinearGradient(colors: [.white.opacity(0.32), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .frame(width: w * 0.045, height: h * 0.46)
                    .offset(x: -w * 0.37, y: -h * 0.16)
                    .blur(radius: 1)
            }
            .frame(width: w, height: h)
            .shadow(color: theme.accent.opacity(0.25 + 0.25 * lv), radius: 30)
        }
    }
}

/// Breathing glow orb whose size follows the level.
private struct OrbCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let pulse = 1 + sin(t * 2.2) * 0.04
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let p = (t * 0.45 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                    Circle().stroke(theme.accent.opacity(0.45 * (1 - p)), lineWidth: 2)
                        .frame(width: s * (0.45 + p * 0.55), height: s * (0.45 + p * 0.55))
                }
                Circle()
                    .fill(RadialGradient(colors: [theme.accent, theme.c2, theme.c1.opacity(0.2)], center: .center, startRadius: 2, endRadius: s * 0.38))
                    .frame(width: s * (0.38 + level * 0.3) * pulse, height: s * (0.38 + level * 0.3) * pulse)
                    .blur(radius: 6)
                    .shadow(color: theme.accent.opacity(0.8), radius: 40)
                Circle().fill(.white.opacity(0.85)).frame(width: s * 0.06, height: s * 0.06).blur(radius: 4)
                    .offset(x: -s * 0.08, y: -s * 0.1)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// Three rotating arcs plus the level ring.
private struct RingsCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let d = s * (1 - Double(i) * 0.16)
                    Circle().trim(from: 0, to: 0.18 + Double(i) * 0.08)
                        .stroke(theme.colors[min(i + 1, 3)].opacity(0.75), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .frame(width: d, height: d)
                        .rotationEffect(.degrees(t * (40 + Double(i) * 25) * (i % 2 == 0 ? 1 : -1)))
                }
                BatteryRing(theme: theme, level: level, lineWidth: s * 0.06)
                    .frame(width: s * 0.58, height: s * 0.58)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// Huge gradient number with a moving sheen.
private struct DigitsCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let sheen = (t * 0.35).truncatingRemainder(dividingBy: 1)
            Text("\(Int((level * 100).rounded()))")
                .font(.system(size: g.size.height * 0.62, weight: .black, design: theme.fontDesign))
                .monospacedDigit()
                .minimumScaleFactor(0.3)
                .lineLimit(1)
                .foregroundStyle(LinearGradient(colors: [theme.c2, theme.accent], startPoint: .bottom, endPoint: .top))
                .overlay {
                    LinearGradient(stops: [.init(color: .clear, location: max(0, sheen - 0.15)),
                                           .init(color: .white.opacity(0.7), location: sheen),
                                           .init(color: .clear, location: min(1, sheen + 0.15))],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .mask(Text("\(Int((level * 100).rounded()))")
                            .font(.system(size: g.size.height * 0.62, weight: .black, design: theme.fontDesign))
                            .monospacedDigit().minimumScaleFactor(0.3).lineLimit(1))
                }
                .shadow(color: theme.accent.opacity(0.5), radius: 30)
                .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// Bouncing equalizer bars, lit up to the level.
private struct BarsCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let n = 14
            let gap = g.size.width * 0.018
            let bw = (g.size.width - gap * Double(n - 1)) / Double(n)
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(0..<n, id: \.self) { i in
                    let lit = Double(i) / Double(n) < level
                    let bounce = (sin(t * 3 + Double(i) * 0.7) * 0.5 + 0.5)
                    let h = g.size.height * (0.25 + 0.6 * bounce * (lit ? 1 : 0.35))
                    Capsule()
                        .fill(lit ? AnyShapeStyle(LinearGradient(colors: [theme.c2, theme.accent], startPoint: .bottom, endPoint: .top))
                                  : AnyShapeStyle(theme.ink.opacity(0.1)))
                        .frame(width: bw, height: h)
                        .shadow(color: lit ? theme.accent.opacity(0.5) : .clear, radius: 8)
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .bottom)
        }
    }
}

/// The theme's real photo object floats and fills with colour from the bottom up as the battery charges.
private struct ObjectCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let bob = sin(t * 1.3) * s * 0.025
            let tilt = sin(t * 0.9) * 3
            ZStack {
                // halo that grows with the level
                Circle()
                    .fill(RadialGradient(colors: [theme.accent.opacity(0.55), theme.accent.opacity(0)], center: .center, startRadius: 4, endRadius: s * 0.5))
                    .frame(width: s * (0.7 + level * 0.35), height: s * (0.7 + level * 0.35))
                    .scaleEffect(1 + sin(t * 2.1) * 0.03)
                if let img = Cutouts.trimmed(theme, 1) {
                    ZStack {
                        // uncharged part: dim and grey
                        Image(uiImage: img).resizable().scaledToFit()
                            .saturation(0).brightness(-0.35).opacity(0.45)
                        // charged part: full colour, revealed from the bottom
                        Image(uiImage: img).resizable().scaledToFit()
                            .mask(alignment: .bottom) {
                                GeometryReader { m in
                                    VStack(spacing: 0) {
                                        Spacer(minLength: 0)
                                        LinearGradient(colors: [.white.opacity(0), .white], startPoint: .top, endPoint: .init(x: 0.5, y: 0.08))
                                            .frame(height: m.size.height * min(1, level + 0.04))
                                    }
                                }
                            }
                            .shadow(color: theme.accent.opacity(0.5 * level), radius: 18)
                        // glowing fill line at the level
                        GeometryReader { m in
                            Capsule().fill(.white).frame(height: 2).blur(radius: 1.5)
                                .shadow(color: theme.accent, radius: 8)
                                .position(x: m.size.width / 2, y: m.size.height * (1 - level))
                                .opacity(level < 0.99 ? 0.8 : 0)
                        }
                        .mask(Image(uiImage: img).resizable().scaledToFit())
                    }
                    .aspectRatio(img.size, contentMode: .fit)
                    .frame(maxWidth: s * 0.82, maxHeight: s * 0.82)
                    .rotationEffect(.degrees(tilt))
                    .offset(y: bob)
                    // ground shadow
                    Ellipse().fill(.black.opacity(0.28)).frame(width: s * 0.42, height: s * 0.05).blur(radius: 8)
                        .scaleEffect(1 - bob / (s * 0.2))
                        .offset(y: s * 0.44)
                } else {
                    OrbCharge(theme: theme, level: level, t: t)
                }
                // sparkles rising through the object
                Canvas { ctx, size in
                    for i in 0..<18 {
                        let seed = Double(i) * 7.31
                        let x = (sin(seed) * 0.5 + 0.5) * size.width * 0.7 + size.width * 0.15
                        let p = (t * (0.08 + (cos(seed) * 0.5 + 0.5) * 0.1) + Double(i) * 0.173).truncatingRemainder(dividingBy: 1)
                        let y = size.height * (0.9 - p * 0.85)
                        let r = 1.5 + (sin(seed * 2) * 0.5 + 0.5) * 2.5
                        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                 with: .color(.white.opacity(0.7 * sin(p * .pi))))
                    }
                }
                .allowsHitTesting(false)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// An instant photo of the theme that develops as you charge: blank and pale at 0%, full colour at 100%.
private struct DevelopCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height * 0.82)
            let dev = min(1, max(0, level))
            VStack(spacing: 0) {
                ZStack {
                    Color(red: 0.16, green: 0.15, blue: 0.14)
                    if let img = theme.widgetPhoto(0) ?? theme.wallPhoto(0) {
                        Image(uiImage: img).resizable().scaledToFill()
                            .saturation(dev)
                            .brightness(0.35 * (1 - dev))
                            .contrast(0.55 + 0.45 * dev)
                            .blur(radius: 6 * (1 - dev))
                            .opacity(0.15 + 0.85 * dev)
                    }
                    // milky film that clears as it develops
                    LinearGradient(colors: [Color(red: 0.55, green: 0.6, blue: 0.62), Color(red: 0.42, green: 0.45, blue: 0.5)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .opacity(0.75 * (1 - dev))
                }
                .frame(width: s * 0.86, height: s * 0.86)
                .clipped()
                .padding(.top, s * 0.07)
                HStack {
                    Text(theme.name.lowercased())
                        .font(.system(size: s * 0.06, weight: .medium, design: .serif).italic())
                    Spacer()
                    Text("\(Int((level * 100).rounded()))%")
                        .font(.system(size: s * 0.08, weight: .semibold, design: .rounded)).monospacedDigit()
                }
                .foregroundStyle(Color(white: 0.22))
                .padding(.horizontal, s * 0.07)
                .frame(height: s * 0.2)
            }
            .frame(width: s)
            .background(Color(red: 0.98, green: 0.97, blue: 0.94))
            .shadow(color: .black.opacity(0.4), radius: 18, y: 10)
            .rotationEffect(.degrees(-3 + sin(t * 0.6) * 1.2))
            .offset(y: sin(t * 0.9) * 4)
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// A round window into the theme photo, slowly drifting, ringed by 60 ticks that light up with the level.
private struct PortalCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let lit = Int((level * 60).rounded())
            ZStack {
                Circle().fill(RadialGradient(colors: [theme.accent.opacity(0.5), .clear], center: .center, startRadius: s * 0.2, endRadius: s * 0.55))
                    .scaleEffect(1 + sin(t * 1.7) * 0.03)
                ForEach(0..<60, id: \.self) { i in
                    Capsule()
                        .fill(i < lit ? theme.accent : theme.ink.opacity(0.15))
                        .frame(width: s * 0.012, height: s * (i % 5 == 0 ? 0.06 : 0.04))
                        .shadow(color: i < lit ? theme.accent : .clear, radius: 4)
                        .offset(y: -s * 0.46)
                        .rotationEffect(.degrees(Double(i) * 6))
                }
                Group {
                    if let img = theme.wallPhoto(0) ?? theme.widgetPhoto(0) {
                        Image(uiImage: img).resizable().scaledToFill()
                            .scaleEffect(1.25 + sin(t * 0.15) * 0.08)
                            .offset(x: sin(t * 0.11) * s * 0.05, y: cos(t * 0.13) * s * 0.04)
                    } else {
                        ThemeArt(theme: theme, variant: 1)
                    }
                }
                .frame(width: s * 0.78, height: s * 0.78)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1.5))
                .overlay(
                    Circle().fill(LinearGradient(colors: [.white.opacity(0.28), .clear], startPoint: .topLeading, endPoint: .center))
                        .frame(width: s * 0.78, height: s * 0.78)
                )
                .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
                // motes drifting into the portal
                Canvas { ctx, size in
                    let c = CGPoint(x: size.width / 2, y: size.height / 2)
                    for i in 0..<18 {
                        let seed = Double(i) * 7.31
                        let a = seed + t * 0.25
                        let phase = (t * 0.18 + Double(i) / 18).truncatingRemainder(dividingBy: 1)
                        let r = s * (0.62 - phase * 0.24)
                        let p = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
                        let d = 2 + (sin(seed) * 0.5 + 0.5) * 3
                        ctx.fill(Path(ellipseIn: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)),
                                 with: .color(theme.accent.opacity(0.8 * (1 - phase))))
                    }
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// The level as a glowing neon sign on the theme photo, with a soft flicker.
private struct NeonCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let flick = (sin(t * 23) > 0.97 || sin(t * 7.3) > 0.995) ? 0.55 : 1.0
            ZStack {
                Group {
                    if let img = theme.widgetPhoto(1) ?? theme.wallPhoto(0) {
                        Image(uiImage: img).resizable().scaledToFill().brightness(-0.35).saturation(0.6)
                    } else { Color.black }
                }
                .frame(width: g.size.width, height: g.size.height)
                .clipShape(RoundedRectangle(cornerRadius: s * 0.12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: s * 0.12, style: .continuous).strokeBorder(theme.accent.opacity(0.6), lineWidth: 2))
                VStack(spacing: s * 0.02) {
                    Text("\(Int((level * 100).rounded()))%")
                        .font(.system(size: s * 0.34, weight: .regular, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.white)
                        .shadow(color: theme.accent, radius: 2)
                        .shadow(color: theme.accent, radius: 10)
                        .shadow(color: theme.accent, radius: 26)
                        .opacity(flick)
                    Text("CHARGING")
                        .font(.system(size: s * 0.07, weight: .semibold, design: .rounded)).tracking(s * 0.02)
                        .foregroundStyle(theme.accent)
                        .shadow(color: theme.accent, radius: 8)
                    // tube bar
                    Capsule().fill(theme.ink.opacity(0.12))
                        .frame(width: s * 0.6, height: s * 0.03)
                        .overlay(alignment: .leading) {
                            Capsule().fill(.white).frame(width: s * 0.6 * max(0.03, level), height: s * 0.03)
                                .shadow(color: theme.accent, radius: 6).shadow(color: theme.accent, radius: 14)
                        }
                        .padding(.top, s * 0.04)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// The theme's glass jar filling with its photo: a slow wave on the surface, sparks rising inside, a gentle bob.
private struct JarCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    // Inside of the jar body in the 512px art (same numbers as PowerJarFace).
    private let top = 0.235, bottom = 0.897, left = 0.23, right = 0.77
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height) * 0.92
            let lv = max(0, min(1, level))
            let bob = sin(t * 1.2) * s * 0.012
            if let empty = Cutouts.image(theme, 10), let full = Cutouts.image(theme, 11) {
                ZStack {
                    Circle().fill(RadialGradient(colors: [theme.accent.opacity(0.35 + 0.25 * lv), .clear], center: .center, startRadius: 2, endRadius: s * 0.55))
                        .frame(width: s * 1.1, height: s * 1.1)
                    ZStack {
                        Image(uiImage: empty).resizable().interpolation(.high).frame(width: s, height: s)
                        Image(uiImage: full).resizable().interpolation(.high).frame(width: s, height: s)
                            .mask { JarWave(level: lv, t: t, top: top, bottom: bottom) }
                        // sparks rising through the full part
                        Canvas { ctx, size in
                            let surf = size.height * (bottom - (bottom - top) * lv)
                            for i in 0..<26 {
                                let sd = Double(i) * 12.9898
                                let x = size.width * (left + 0.04 + (sin(sd) * 0.5 + 0.5) * (right - left - 0.08))
                                let ph = (t * (0.07 + (cos(sd) * 0.5 + 0.5) * 0.1) + Double(i) * 0.173).truncatingRemainder(dividingBy: 1)
                                let y = size.height * bottom - ph * (size.height * bottom - surf)
                                let r = size.width * (0.004 + (sin(sd * 3) * 0.5 + 0.5) * 0.007)
                                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                         with: .color(.white.opacity(0.7 * (1 - ph))))
                            }
                        }
                        .frame(width: s, height: s)
                        .blendMode(.plusLighter)
                    }
                    .offset(y: bob)
                    .shadow(color: theme.accent.opacity(0.35 * lv), radius: 24)
                }
                .frame(width: g.size.width, height: g.size.height)
            } else {
                LiquidCharge(theme: theme, level: level, t: t)
            }
        }
    }
}

/// The theme's retro TV: static that clears as the battery fills, the picture flickering through, a rolling
/// scan bar and the level in green on-screen digits.
private struct TVCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let lv = max(0, min(1, level))
            let pane = CGRect(x: s * 0.149, y: s * 0.279, width: s * 0.54, height: s * 0.54)
            if let cab = Cutouts.image(theme, 14), let glass = Cutouts.image(theme, 15), let mask = Cutouts.image(theme, 16) {
                ZStack(alignment: .topLeading) {
                    ZStack {
                        Group {
                            if let ph = theme.widgetPhoto(Int(t / 20)) { Image(uiImage: ph).resizable().scaledToFill() }
                            else { ThemeArt(theme: theme, variant: 1) }
                        }
                        .frame(width: pane.width, height: pane.height).clipped()
                        .brightness(0.04 * sin(t * 23) - 0.3 * (1 - lv))
                        Canvas { ctx, size in
                            let frame = Int(t * 24)
                            func r(_ i: Int, _ k: Int) -> Double {
                                Double(((i &* 73_856_093) ^ (k &* 19_349_663) ^ (frame &* 83_492_791)) & 0xFFFF) / 65_535
                            }
                            let n = Int(900 * (1 - lv) + 40)
                            for i in 0..<n {
                                let x = r(i, 1) * size.width, y = r(i, 2) * size.height
                                let gray = r(i, 3)
                                ctx.fill(Path(CGRect(x: x, y: y, width: 3, height: 2)), with: .color(Color(white: gray).opacity(0.85)))
                            }
                            let roll = (t * 0.35).truncatingRemainder(dividingBy: 1) * size.height
                            ctx.fill(Path(CGRect(x: 0, y: roll, width: size.width, height: size.height * 0.08)),
                                     with: .linearGradient(Gradient(colors: [.clear, .white.opacity(0.18), .clear]),
                                                           startPoint: CGPoint(x: 0, y: roll), endPoint: CGPoint(x: 0, y: roll + size.height * 0.08)))
                        }
                        .frame(width: pane.width, height: pane.height)
                        .opacity(0.25 + 0.75 * (1 - lv))
                    }
                    .offset(x: pane.minX, y: pane.minY)
                    .frame(width: s, height: s, alignment: .topLeading)
                    .mask(Image(uiImage: mask).resizable().frame(width: s, height: s))
                    Image(uiImage: glass).resizable().frame(width: s, height: s)
                    Text("CH \(Int((lv * 100).rounded()))%")
                        .font(.system(size: s * 0.055, weight: .bold, design: .monospaced)).monospacedDigit()
                        .foregroundStyle(Color(red: 0.55, green: 1, blue: 0.55))
                        .shadow(color: .green.opacity(0.9), radius: s * 0.012)
                        .rotationEffect(.degrees(-3))
                        .offset(x: s * 0.2, y: s * 0.32)
                    Image(uiImage: cab).resizable().interpolation(.high).frame(width: s, height: s)
                }
                .frame(width: s, height: s)
                .shadow(color: theme.accent.opacity(0.3), radius: 30)
                .frame(width: g.size.width, height: g.size.height)
            } else {
                LiquidCharge(theme: theme, level: level, t: t)
            }
        }
    }
}

/// Snow globe: snow keeps falling inside the theme's globe while it charges, piling up on the floor as the
/// battery fills; the percent is engraved on the brass plate of the base.
private struct GlobeCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let lv = max(0, min(1, level))
            let cx = 0.4995, cy = 0.4145, rad = 0.3115
            if let base = Cutouts.image(theme, 21), let glass = Cutouts.image(theme, 22), let mask = Cutouts.image(theme, 23) {
                ZStack(alignment: .topLeading) {
                    ZStack(alignment: .topLeading) {
                        Group {
                            if let ph = theme.widgetPhoto(Int(t / 30)) { Image(uiImage: ph).resizable().scaledToFill() }
                            else { ThemeArt(theme: theme, variant: 2) }
                        }
                        .frame(width: s * rad * 2, height: s * rad * 2).clipped()
                        .brightness(-0.18 * (1 - lv))
                        .offset(x: s * (cx - rad), y: s * (cy - rad))
                        Canvas { ctx, size in
                            func r(_ i: Int, _ k: Int) -> Double {
                                var x = UInt64(truncatingIfNeeded: (i &* 73_856_093) ^ (k &* 19_349_663))
                                x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33
                                return Double(x % 10_000) / 10_000
                            }
                            let S = size.width
                            // The pile on the glass floor, higher as the battery fills.
                            let floorY = cy + rad * 0.97, pileTop = cy + rad * (0.9 - 0.38 * lv)
                            var pile = Path()
                            pile.move(to: CGPoint(x: (cx - rad) * S, y: floorY * S))
                            for k in 0...24 {
                                let u = Double(k) / 24, x = cx - rad + 2 * rad * u
                                let bump = 0.012 * sin(u * 9 + 1.3) + 0.008 * sin(u * 23)
                                pile.addLine(to: CGPoint(x: x * S, y: (pileTop + rad * 0.12 * pow(2 * u - 1, 2) + bump) * S))
                            }
                            pile.addLine(to: CGPoint(x: (cx + rad) * S, y: floorY * S)); pile.closeSubpath()
                            ctx.fill(pile, with: .linearGradient(Gradient(colors: [.white, Color(white: 0.82)]),
                                                                 startPoint: CGPoint(x: 0, y: pileTop * S), endPoint: CGPoint(x: 0, y: floorY * S)))
                            // Falling snow, faster while charging hard, swaying as it goes.
                            let speed = 0.05 + 0.07 * (1 - lv)
                            for i in 0..<110 {
                                let fall = (r(i, 1) + t * speed * (0.6 + 0.8 * r(i, 2))).truncatingRemainder(dividingBy: 1)
                                let y = cy - rad + 2 * rad * fall
                                let half = sqrt(max(0, rad * rad - (y - cy) * (y - cy)))
                                let x = cx + (r(i, 3) * 2 - 1) * half * 0.92 + 0.012 * sin(t * (0.8 + r(i, 4)) + Double(i))
                                let d = S * (0.006 + 0.012 * r(i, 5))
                                ctx.fill(Path(ellipseIn: CGRect(x: x * S - d / 2, y: y * S - d / 2, width: d, height: d)),
                                         with: .color(.white.opacity(0.7 + 0.3 * r(i, 6))))
                            }
                        }
                        .frame(width: s, height: s)
                    }
                    .frame(width: s, height: s, alignment: .topLeading)
                    .mask(Image(uiImage: mask).resizable().frame(width: s, height: s))
                    Image(uiImage: glass).resizable().frame(width: s, height: s)
                    Image(uiImage: base).resizable().interpolation(.high).frame(width: s, height: s)
                    Text("\(Int((lv * 100).rounded()))%")
                        .font(.system(size: s * 0.052, weight: .heavy, design: .serif)).monospacedDigit()
                        .foregroundStyle(Color(red: 0.93, green: 0.82, blue: 0.52))
                        .shadow(color: .black.opacity(0.7), radius: 1, y: 1)
                        .frame(width: s, height: s * 0.07)
                        .offset(y: s * 0.78)
                }
                .frame(width: s, height: s)
                .shadow(color: theme.accent.opacity(0.3), radius: 30)
                .frame(width: g.size.width, height: g.size.height)
            } else {
                LiquidCharge(theme: theme, level: level, t: t)
            }
        }
    }
}

/// Lava lamp charging: the more charge, the more wax. Blobs keep rising off the pool and sinking back, live,
/// and the lamp glows brighter as it fills.
private struct LavaCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let lv = max(0, min(1, level))
            if let lamp = Cutouts.image(theme, 26), let glass = Cutouts.image(theme, 27), let mask = Cutouts.image(theme, 28) {
                ZStack {
                    Image(uiImage: mask).resizable().renderingMode(.template).foregroundStyle(theme.accent)
                        .blur(radius: s * 0.09).opacity(0.25 + 0.5 * lv)
                    ZStack {
                        LinearGradient(colors: [theme.c0.opacity(0.8), theme.c0], startPoint: .top, endPoint: .bottom)
                        Canvas { ctx, _ in
                            ctx.addFilter(.alphaThreshold(min: 0.5, color: theme.accent))
                            ctx.addFilter(.blur(radius: s * 0.02))
                            ctx.drawLayer { l in
                                // Pool on the coil, deeper with charge.
                                let pool = s * (0.05 + 0.10 * lv)
                                l.fill(Path(ellipseIn: CGRect(x: s * 0.36, y: s * 0.69 - pool, width: s * 0.28, height: pool * 1.4)), with: .color(.black))
                                let n = 3 + Int(lv * 7)
                                for i in 0..<n {
                                    let k = Double(i)
                                    let speed = 0.035 + 0.012 * k.truncatingRemainder(dividingBy: 3)
                                    let ph = (t * speed + k * 0.29).truncatingRemainder(dividingBy: 1)
                                    let y = 0.64 - 0.42 * (0.5 - 0.5 * cos(ph * 2 * .pi))
                                    let half = 0.045 + 0.10 * (y - 0.22) / 0.44
                                    let x = 0.5 + half * sin(k * 2.1 + t * 0.21)
                                    let r = s * (0.022 + 0.008 * k.truncatingRemainder(dividingBy: 4)) * (0.8 + 0.4 * lv)
                                    l.fill(Path(ellipseIn: CGRect(x: s * x - r, y: s * y - r * 1.3, width: r * 2, height: r * 2.6)), with: .color(.black))
                                }
                            }
                        }
                        LinearGradient(colors: [.white.opacity(0.18), .clear, .black.opacity(0.25)], startPoint: .leading, endPoint: .trailing)
                    }
                    .mask(Image(uiImage: mask).resizable())
                    Image(uiImage: glass).resizable()
                    Image(uiImage: lamp).resizable().interpolation(.high)
                    Text("\(Int((lv * 100).rounded()))%")
                        .font(.system(size: s * 0.05, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.white.opacity(0.9))
                        .shadow(color: .black.opacity(0.7), radius: 1, y: 1)
                        .offset(y: s * 0.355)
                }
                .frame(width: s, height: s)
                .frame(width: g.size.width, height: g.size.height)
            } else {
                LiquidCharge(theme: theme, level: level, t: t)
            }
        }
    }
}

/// Mask for the full jar: everything under a slow, gently moving wave at the level.
private struct JarWave: Shape {
    let level: Double; let t: Double; let top: Double; let bottom: Double
    func path(in r: CGRect) -> Path {
        let y0 = r.height * (bottom - (bottom - top) * level)
        let amp = level > 0.98 ? 0 : r.height * 0.008
        var p = Path(); p.move(to: CGPoint(x: 0, y: y0))
        for i in 0...40 {
            let x = r.width * Double(i) / 40
            p.addLine(to: CGPoint(x: x, y: y0 + sin(x / r.width * 9 + t * 2.2) * amp + sin(x / r.width * 4 - t * 1.3) * amp * 0.6))
        }
        p.addLine(to: CGPoint(x: r.width, y: r.height)); p.addLine(to: CGPoint(x: 0, y: r.height)); p.closeSubpath()
        return p
    }
}

/// A tall candle in the theme's holder that grows back as the phone charges, flame flickering live.
private struct CandleCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        if Cutouts.image(theme, 36) != nil {
            // CandleFace flickers once a minute of its clock; run its clock 60x so the flame moves every second.
            CandleFace(theme: theme, level: level, charging: true, date: Date(timeIntervalSince1970: t * 60))
        } else {
            JarCharge(theme: theme, level: level, t: t)
        }
    }
}

/// The theme's fish tank with the fish swimming live and the charge under it.
private struct AquariumCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        if Cutouts.image(theme, 33) != nil {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                ZStack {
                    FishTankFace(theme: theme, date: Date(timeIntervalSince1970: t * 40))
                    Text("\(Int((max(0, min(1, level)) * 100).rounded()))%")
                        .font(.system(size: s * 0.07, weight: .heavy, design: theme.fontDesign)).monospacedDigit()
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
                        .offset(y: s * 0.36)
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            LiquidCharge(theme: theme, level: level, t: t)
        }
    }
}

/// Northern lights in the theme's colours: curtains that climb higher as the battery fills, over a
/// field of slowly twinkling stars.
private struct AuroraCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        Canvas { ctx, size in
            let lv = max(0, min(1, level))
            let w = size.width, h = size.height
            // Stars, fixed places, each on its own slow twinkle.
            for i in 0..<46 {
                let sd = Double(i) * 78.233
                let x = (sin(sd) * 0.5 + 0.5) * w
                let y = (cos(sd * 1.7) * 0.5 + 0.5) * h * 0.8
                let tw = 0.25 + 0.6 * (sin(t * (0.6 + Double(i % 5) * 0.3) + sd) * 0.5 + 0.5)
                let d = 0.8 + Double(i % 3) * 0.7
                ctx.fill(Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)), with: .color(.white.opacity(tw * 0.8)))
            }
            let palette = [theme.accent, theme.c2, theme.c3, theme.accent]
            var glow = ctx
            glow.blendMode = .plusLighter
            glow.addFilter(.blur(radius: 10))
            for r in 0..<4 {
                let k = Double(r)
                // Lower edge of the curtain, and how tall it hangs: both follow the level.
                let baseK: Double = 0.92 - 0.12 * k
                let base: CGFloat = h * CGFloat(baseK)
                let lvD: Double = Double(lv)
                let tallK: Double = (0.18 + 0.55 * lvD) * (1.0 - 0.15 * k)
                let tall: CGFloat = h * CGFloat(tallK)
                var top: [CGPoint] = []
                var bottom: [CGPoint] = []
                for x in stride(from: CGFloat(-10), through: w + 10, by: 5) {
                    let u = Double(x / w)
                    let a1: Double = u * 5.2 + t * (0.35 + 0.1 * k) + k * 1.9
                    let a2: Double = u * 11 - t * 0.5 + k
                    let sway: Double = sin(a1) * 0.5 + sin(a2) * 0.18
                    let fold: Double = 0.65 + 0.35 * sin(u * 7 + t * 0.8 + k * 2.4)
                    let yb: CGFloat = base + CGFloat(sway) * h * 0.06
                    bottom.append(CGPoint(x: x, y: yb))
                    top.append(CGPoint(x: x, y: yb - tall * CGFloat(fold)))
                }
                var curtain = Path()
                curtain.addLines(bottom)
                for pt in top.reversed() { curtain.addLine(to: pt) }
                curtain.closeSubpath()
                let c = palette[r]
                glow.fill(curtain, with: .linearGradient(Gradient(colors: [c.opacity(0), c.opacity(0.55), c.opacity(0.95)]),
                                                         startPoint: CGPoint(x: 0, y: base - tall), endPoint: CGPoint(x: 0, y: base)))
                var edge = Path()
                edge.addLines(bottom)
                ctx.stroke(edge, with: .color(.white.opacity(0.18 + 0.2 * lv)), lineWidth: 1)
            }
        }
        .mask(LinearGradient(stops: [.init(color: .black, location: 0.7), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
    }
}

/// A ring that lights up to the level, with comets of light racing round it.
private struct OrbitCharge: View {
    let theme: PlugdTheme; let level: Double; let t: Double
    var body: some View {
        Canvas { ctx, size in
            let lv = max(0, min(1, level))
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) * 0.4
            let lw = r * 0.09
            func at(_ a: Double, _ rad: Double) -> CGPoint { CGPoint(x: c.x + cos(a) * rad, y: c.y + sin(a) * rad) }
            let start = -Double.pi / 2
            // Track.
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                       with: .color(.white.opacity(0.08)), lineWidth: lw)
            // Lit arc, glowing.
            var arc = Path()
            arc.addArc(center: c, radius: r, startAngle: .radians(start), endAngle: .radians(start + max(0.02, lv) * 2 * .pi), clockwise: false)
            let shade = GraphicsContext.Shading.conicGradient(Gradient(colors: [theme.c2, theme.accent, theme.c3, theme.c2]),
                                                               center: c, angle: .radians(start))
            var glow = ctx
            glow.blendMode = .plusLighter
            glow.addFilter(.blur(radius: lw * 0.9))
            glow.stroke(arc, with: shade, style: StrokeStyle(lineWidth: lw * 1.6, lineCap: .round))
            ctx.stroke(arc, with: shade, style: StrokeStyle(lineWidth: lw, lineCap: .round))
            // Comets: a bright head and a fading tail, on three lanes around the ring.
            var light = ctx
            light.blendMode = .plusLighter
            let speed = lv >= 0.995 ? 0.25 : 0.9
            for i in 0..<9 {
                let k = Double(i)
                let lane = r + lw * (Double(i % 3) - 1) * 1.6
                let head = start + t * speed * (0.6 + 0.15 * Double(i % 4)) + k * 0.7
                for j in 0..<10 {
                    let a = head - Double(j) * 0.05
                    let p = at(a, lane)
                    let fade = 1 - Double(j) / 10
                    let d = lw * 0.5 * fade + 1
                    light.fill(Path(ellipseIn: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)),
                               with: .color((j == 0 ? Color.white : theme.accent).opacity(0.85 * fade)))
                }
            }
            // Spark at the tip of the arc.
            let tip = at(start + lv * 2 * .pi, r)
            let pulse = lw * (1.1 + 0.3 * sin(t * 6))
            light.fill(Path(ellipseIn: CGRect(x: tip.x - pulse, y: tip.y - pulse, width: pulse * 2, height: pulse * 2)),
                       with: .radialGradient(Gradient(colors: [.white, theme.accent.opacity(0)]), center: tip, startRadius: 0, endRadius: pulse))
        }
    }
}
