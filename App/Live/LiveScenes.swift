import SwiftUI

/// One frame of a live screen at time `t` (seconds). Pure function of time, so the same code plays
/// on screen and renders video frames for Live Photos.
struct LiveFrame: View {
    let scene: LiveScene
    let theme: PlugdTheme
    let t: Double
    /// Float the theme's real object under the clock, bobbing gently (Live Lock Screen with object).
    var object = false
    /// Depth: the wallpaper's own subject is lifted out and drawn in front of the effect, so snow or
    /// petals fall behind it, and it breathes a little closer than the background.
    var depth = false

    var body: some View {
        ZStack {
            if let img = theme.photo(0) {
                // Real wallpaper with a slow drift; the effect plays on top.
                GeometryReader { g in
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: g.size.width, height: g.size.height)
                        .scaleEffect(1.08 + 0.05 * sin(t * 0.09))
                        .offset(x: sin(t * 0.05) * g.size.width * 0.02, y: cos(t * 0.07) * g.size.height * 0.01)
                        .frame(width: g.size.width, height: g.size.height)
                        .clipped()
                        .blur(radius: object ? 18 : (depth && DepthLift.cached(theme) != nil ? 5 : 0))
                        .overlay(Color.black.opacity(object ? 0.22 : (depth && DepthLift.cached(theme) != nil ? 0.12 : 0)))
                }
            }
            if scene == .liquid {
                if !theme.hasPhotos { LiquidMesh(theme: theme, t: t) }
            } else {
                Canvas(rendersAsynchronously: false) { ctx, size in
                    LiveDraw.draw(scene, theme: theme, t: t, ctx: &ctx, size: size)
                }
            }
            if depth, !object, let lift = DepthLift.cached(theme) {
                GeometryReader { g in
                    Image(uiImage: lift.image).resizable().scaledToFill()
                        .frame(width: g.size.width, height: g.size.height)
                        .scaleEffect(1.08 + 0.05 * sin(t * 0.09))
                        .offset(x: sin(t * 0.05) * g.size.width * 0.02, y: cos(t * 0.07) * g.size.height * 0.01)
                        .scaleEffect(1.035 + 0.02 * sin(t * 0.7), anchor: lift.anchor)
                        .offset(y: -g.size.height * 0.006 * (1 + sin(t * 0.7)))
                        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
                        .frame(width: g.size.width, height: g.size.height)
                        .clipped()
                }
            }
            if object, let obj = Cutouts.trimmed(theme, theme.id == "heroSplash" ? 3 : 1) {
                GeometryReader { g in
                    let w = g.size.width, h = g.size.height
                    Ellipse().fill(.black.opacity(0.3)).frame(width: w * 0.45, height: w * 0.05).blur(radius: 10)
                        .scaleEffect(1 - 0.08 * sin(t * 2.1))
                        .position(x: w / 2, y: h * 0.69)
                    Image(uiImage: obj).resizable().scaledToFit()
                        .frame(maxWidth: w * 0.86, maxHeight: h * 0.42)
                        .shadow(color: .black.opacity(0.4), radius: 16, y: 10)
                        .rotationEffect(.degrees(2.5 * sin(t * 1.3)))
                        .offset(y: -h * 0.012 * sin(t * 2.1))
                        .position(x: w / 2, y: h * 0.46)
                }
            }
        }
    }
}

/// Plays a live screen. Pauses itself when off screen or when the app is in the background.
struct LiveSceneView: View {
    let scene: LiveScene
    let theme: PlugdTheme
    var fps: Double = 30
    var paused = false
    var object = false
    var depth = false
    @Environment(\.scenePhase) private var phase
    @State private var lifted = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / fps, paused: paused || phase != .active)) { tl in
            LiveFrame(scene: scene, theme: theme, t: tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600),
                      object: object, depth: depth && lifted)
        }
        .task(id: theme.id) {
            lifted = false
            if depth { lifted = await DepthLift.prepare(theme) }
        }
    }
}

/// The wallpaper's subject, lifted once per theme and kept for the live screens.
@MainActor
enum DepthLift {
    struct Lift { let image: UIImage; let anchor: UnitPoint }
    private static var done: [String: Lift?] = [:]

    static func cached(_ theme: PlugdTheme) -> Lift? { done[theme.id] ?? nil }

    /// Lifts the subject of the theme's wallpaper. False when there is no clear subject (a landscape, a
    /// pattern) or it fills most of the screen, since then there is nothing to pop out.
    @discardableResult
    static func prepare(_ theme: PlugdTheme) async -> Bool {
        if let d = done[theme.id] { return d != nil }
        guard let img = theme.photo(0), let r = await SubjectLift.liftFull(img), r.cover > 0.03, r.cover < 0.6 else {
            done[theme.id] = .some(nil); return false
        }
        done[theme.id] = Lift(image: r.image, anchor: r.anchor)
        return true
    }
}

private struct LiquidMesh: View {
    let theme: PlugdTheme
    let t: Double
    var body: some View {
        let s = Float(t)
        func wob(_ base: Float, _ k: Float, _ amp: Float) -> Float { base + sin(s * 0.6 * k + k * 1.7) * amp }
        let pts: [SIMD2<Float>] = [
            [0, 0], [wob(0.5, 1.1, 0.18), 0], [1, 0],
            [0, wob(0.5, 0.9, 0.18)], [wob(0.5, 1.3, 0.2), wob(0.5, 0.7, 0.2)], [1, wob(0.5, 1.6, 0.18)],
            [0, 1], [wob(0.5, 0.8, 0.18), 1], [1, 1],
        ]
        let c = theme.colors
        let cols: [Color] = [c[0], c[1], c[0], c[2], theme.accent, c[1], c[0], c[3], c[0]]
        return MeshGradient(width: 3, height: 3, points: pts, colors: cols, smoothsColors: true)
    }
}

enum LiveDraw {
    /// Repeatable random number for particle `i`, field `k`.
    static func r(_ i: Int, _ k: Int) -> Double {
        var x = UInt64(truncatingIfNeeded: i &* 73_856_093 ^ k &* 19_349_663 &+ 0x9E3779B9)
        x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33; x = x &* 0xc4ceb9fe1a85ec53; x ^= x >> 33
        return Double(x % 1_000_000) / 1_000_000
    }

    static func bg(_ ctx: inout GraphicsContext, _ size: CGSize, skip: Bool = false, _ colors: [Color]) {
        if skip { return }
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
    }

    static func dot(_ ctx: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ c: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(c))
    }

    static func glow(_ ctx: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ c: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(Gradient(colors: [c, c.opacity(0)]), center: p, startRadius: 0, endRadius: r))
    }

    static func draw(_ scene: LiveScene, theme th: PlugdTheme, t: Double, ctx: inout GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        let photo = th.hasPhotos
        switch scene {
        case .liquid:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])

        case .snowfall:
            bg(&ctx, size, skip: photo, th.isDark ? [th.c0, th.c1] : [th.c1, th.c0.mix(with: th.c2, by: 0.3)])
            glow(&ctx, CGPoint(x: w * 0.7, y: h * 0.18), w * 0.45, th.c3.opacity(0.25))
            for i in 0..<170 {
                let depth = r(i, 1)
                let speed = 30 + depth * 90
                let rad = 0.8 + depth * 3.2
                let y = (r(i, 2) * (h + 20) + t * speed).truncatingRemainder(dividingBy: h + 20) - 10
                let x = r(i, 3) * w + sin(t * (0.4 + depth) + r(i, 4) * 6) * (8 + depth * 22)
                dot(&ctx, CGPoint(x: x, y: y), rad, .white.opacity(0.35 + depth * 0.6))
            }
            // Drift at the bottom
            var drift = Path()
            drift.move(to: CGPoint(x: 0, y: h))
            drift.addLine(to: CGPoint(x: 0, y: h * 0.93))
            drift.addCurve(to: CGPoint(x: w, y: h * 0.91), control1: CGPoint(x: w * 0.3, y: h * 0.88), control2: CGPoint(x: w * 0.7, y: h * 0.96))
            drift.addLine(to: CGPoint(x: w, y: h)); drift.closeSubpath()
            ctx.fill(drift, with: .color(.white.opacity(0.92)))

        case .holidayLights:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            let palette = [th.c2, th.c3, th.accent, Color(hex: "FFE7A3")]
            for row in 0..<4 {
                let y0 = h * (0.1 + 0.22 * Double(row))
                let sag = h * 0.07
                let sway = sin(t * 0.8 + Double(row)) * h * 0.008
                var wire = Path()
                wire.move(to: CGPoint(x: -10, y: y0))
                wire.addQuadCurve(to: CGPoint(x: w + 10, y: y0), control: CGPoint(x: w / 2, y: y0 + sag * 2 + sway))
                ctx.stroke(wire, with: .color(.black.opacity(0.55)), lineWidth: 1.6)
                let n = 10
                for k in 0..<n {
                    let u = (Double(k) + 0.5) / Double(n)
                    let x = -10 + (w + 20) * u
                    let y = (1 - u) * (1 - u) * y0 + 2 * (1 - u) * u * (y0 + sag * 2 + sway) + u * u * y0
                    let idx = row * n + k
                    let on = 0.55 + 0.45 * sin(t * (1.5 + r(idx, 1) * 2.5) + r(idx, 2) * 6)
                    let c = palette[(k + row) % palette.count]
                    glow(&ctx, CGPoint(x: x, y: y + w * 0.035), w * 0.11, c.opacity(0.55 * on))
                    let bulb = CGRect(x: x - w * 0.016, y: y + 3, width: w * 0.032, height: w * 0.05)
                    ctx.fill(Path(ellipseIn: bulb), with: .color(c.opacity(0.45 + 0.55 * on)))
                }
            }

        case .fireworks:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            let period = 2.6
            for b in 0..<5 {
                let offset = Double(b) * period / 5 * 2
                let cycle = floor((t + offset) / period)
                let local = (t + offset).truncatingRemainder(dividingBy: period)
                let seed = Int(cycle) * 7 + b * 131
                let cx = w * (0.15 + 0.7 * r(seed, 1)), cy = h * (0.15 + 0.4 * r(seed, 2))
                let colors = [th.c2, th.c3, th.accent, .white]
                let col = colors[Int(r(seed, 3) * 4) % 4]
                if local < 0.5 {
                    // Rocket going up
                    let p = local / 0.5
                    dot(&ctx, CGPoint(x: cx, y: h - (h - cy) * p), 2.2, col)
                    glow(&ctx, CGPoint(x: cx, y: h - (h - cy) * p + 10), 8, col.opacity(0.5))
                } else {
                    let p = (local - 0.5) / (period - 0.5)
                    let fade = max(0, 1 - p)
                    ctx.drawLayer { l in
                        l.blendMode = .plusLighter
                        for k in 0..<46 {
                            let a = Double(k) / 46 * .pi * 2 + r(seed, 4)
                            let sp = w * (0.22 + 0.08 * r(seed + k, 5))
                            let d = sp * (1 - pow(1 - p, 3))
                            let pt = CGPoint(x: cx + cos(a) * d, y: cy + sin(a) * d + h * 0.06 * p * p)
                            dot(&l, pt, 2.4 * fade + 0.4, col.opacity(fade))
                        }
                        glow(&l, CGPoint(x: cx, y: cy), w * 0.25 * fade, col.opacity(0.25 * fade))
                    }
                }
            }

        case .aurora:
            bg(&ctx, size, skip: photo, [th.c0, th.c0, th.c1])
            for i in 0..<120 {
                let tw = 0.5 + 0.5 * sin(t * (1 + r(i, 1) * 2) + r(i, 2) * 9)
                dot(&ctx, CGPoint(x: r(i, 3) * w, y: r(i, 4) * h * 0.7), 0.6 + r(i, 5) * 1.2, .white.opacity(0.25 + 0.6 * tw))
            }
            let bands = [th.c2, th.c3, th.accent]
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: w * 0.025))
                l.blendMode = .plusLighter
                for (bi, c) in bands.enumerated() {
                    let base = h * (0.28 + 0.1 * Double(bi))
                    var x = 0.0
                    while x <= w {
                        let u = x / w
                        let y = base + sin(u * 5 + t * (0.35 + 0.1 * Double(bi)) + Double(bi)) * h * 0.05 + sin(u * 11 - t * 0.6) * h * 0.015
                        let height = h * (0.12 + 0.08 * sin(u * 7 + t * 0.5 + Double(bi) * 2))
                        let rect = CGRect(x: x, y: y - height, width: 5, height: height)
                        l.fill(Path(rect), with: .linearGradient(Gradient(colors: [c.opacity(0), c.opacity(0.55), c.opacity(0.0)]),
                                                                  startPoint: CGPoint(x: x, y: rect.minY), endPoint: CGPoint(x: x, y: rect.maxY)))
                        x += 5
                    }
                }
            }
            var ground = Path()
            ground.move(to: CGPoint(x: 0, y: h)); ground.addLine(to: CGPoint(x: 0, y: h * 0.86))
            ground.addCurve(to: CGPoint(x: w, y: h * 0.84), control1: CGPoint(x: w * 0.35, y: h * 0.8), control2: CGPoint(x: w * 0.6, y: h * 0.9))
            ground.addLine(to: CGPoint(x: w, y: h)); ground.closeSubpath()
            ctx.fill(ground, with: .color(th.c0))

        case .fireflies:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                for i in 0..<46 {
                    let x = r(i, 1) * w + sin(t * (0.2 + r(i, 2) * 0.4) + r(i, 3) * 6) * w * 0.12
                    let y = r(i, 4) * h + cos(t * (0.15 + r(i, 5) * 0.35) + r(i, 6) * 6) * h * 0.06
                    let pulse = max(0, sin(t * (0.8 + r(i, 7)) + r(i, 8) * 6))
                    let c = i % 3 == 0 ? th.accent : th.c3
                    glow(&l, CGPoint(x: x, y: y), 10 + 18 * pulse, c.opacity(0.55 * pulse))
                    dot(&l, CGPoint(x: x, y: y), 1.6, .white.opacity(0.4 + 0.6 * pulse))
                }
            }

        case .starfield:
            bg(&ctx, size, skip: photo, [th.c0, th.c1.mix(with: th.c0, by: 0.5)])
            let center = CGPoint(x: w / 2, y: h * 0.42)
            for i in 0..<220 {
                let z = 1 - ((r(i, 1) + t * 0.12).truncatingRemainder(dividingBy: 1))
                let a = r(i, 2) * .pi * 2
                let spread = max(w, h) * 0.9
                let d = spread * (0.02 / max(0.02, z))
                let d2 = spread * (0.02 / max(0.02, z + 0.04))
                let p1 = CGPoint(x: center.x + cos(a) * d, y: center.y + sin(a) * d)
                let p2 = CGPoint(x: center.x + cos(a) * d2, y: center.y + sin(a) * d2)
                var s = Path(); s.move(to: p2); s.addLine(to: p1)
                let c = i % 5 == 0 ? th.accent : (i % 7 == 0 ? th.c3 : .white)
                ctx.stroke(s, with: .color(c.opacity(min(1, (1 - z) * 1.6))), lineWidth: 0.6 + (1 - z) * 2.4)
            }

        case .rain:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            // City lights, out of focus
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: w * 0.02))
                for i in 0..<26 {
                    let c = [th.c2, th.c3, th.accent][i % 3]
                    let flick = 0.7 + 0.3 * sin(t * (0.5 + r(i, 9)) + r(i, 8) * 5)
                    glow(&l, CGPoint(x: r(i, 1) * w, y: h * (0.55 + 0.4 * r(i, 2))), w * (0.05 + 0.07 * r(i, 3)), c.opacity(0.55 * flick))
                }
            }
            for i in 0..<160 {
                let speed = 600 + r(i, 1) * 500
                let len = 14 + r(i, 2) * 26
                let y = (r(i, 3) * (h + 100) + t * speed).truncatingRemainder(dividingBy: h + 100) - 50
                let x = r(i, 4) * (w + 60) - 30 + (y / h) * -20
                var s = Path(); s.move(to: CGPoint(x: x, y: y)); s.addLine(to: CGPoint(x: x - 3, y: y + len))
                ctx.stroke(s, with: .color(.white.opacity(0.18 + 0.3 * r(i, 5))), lineWidth: 1)
            }
            // Drops on glass
            for i in 0..<34 {
                let slide = (t * (0.02 + r(i, 6) * 0.05) + r(i, 7)).truncatingRemainder(dividingBy: 1)
                let p = CGPoint(x: r(i, 8) * w, y: slide * h)
                let rad = 2 + r(i, 9) * 5
                dot(&ctx, p, rad, .white.opacity(0.14))
                dot(&ctx, CGPoint(x: p.x - rad * 0.3, y: p.y - rad * 0.3), rad * 0.3, .white.opacity(0.4))
            }

        case .embers:
            bg(&ctx, size, skip: photo, [th.c0, th.c0, th.c1])
            glow(&ctx, CGPoint(x: w / 2, y: h * 1.05), w * 0.9, th.c2.opacity(0.55 + 0.08 * sin(t * 3)))
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                for i in 0..<90 {
                    let life = 3 + r(i, 1) * 4
                    let p = ((t + r(i, 2) * life) / life).truncatingRemainder(dividingBy: 1)
                    let x = r(i, 3) * w + sin(t * 1.3 + r(i, 4) * 6) * 18 + p * (r(i, 5) - 0.5) * 60
                    let y = h * (1.02 - p * (0.6 + 0.4 * r(i, 6)))
                    let c = [th.accent, th.c3, th.c2][i % 3]
                    let fade = (1 - p) * (0.6 + 0.4 * sin(t * 9 + Double(i)))
                    glow(&l, CGPoint(x: x, y: y), 7, c.opacity(0.5 * fade))
                    dot(&l, CGPoint(x: x, y: y), 1.4 + r(i, 7) * 1.4, c.opacity(fade))
                }
            }

        case .lava:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            ctx.drawLayer { l in
                l.addFilter(.alphaThreshold(min: 0.5, color: th.accent))
                l.addFilter(.blur(radius: w * 0.05))
                l.drawLayer { b in
                    for i in 0..<9 {
                        let x = w * (0.2 + 0.6 * r(i, 1)) + sin(t * (0.2 + 0.1 * r(i, 2)) + Double(i)) * w * 0.18
                        let y = h * 0.5 + sin(t * (0.12 + 0.12 * r(i, 3)) + r(i, 4) * 6) * h * 0.42
                        let rad = w * (0.1 + 0.08 * r(i, 5))
                        dot(&b, CGPoint(x: x, y: y), rad, .black)
                    }
                }
            }
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                glow(&l, CGPoint(x: w / 2, y: h), w * 0.8, th.c3.opacity(0.25))
            }

        case .petals, .leaves, .hearts:
            bg(&ctx, size, skip: photo, th.isDark ? [th.c0, th.c1] : [th.c0, th.c1])
            let rising = scene == .hearts
            let colors: [Color] = scene == .leaves ? [th.c2, th.accent, th.c3] : [th.c3, th.accent, th.c2]
            for i in 0..<48 {
                let depth = r(i, 1)
                let speed = 25 + depth * 60
                let travel = (r(i, 2) * (h + 60) + t * speed).truncatingRemainder(dividingBy: h + 60) - 30
                let y = rising ? h - travel : travel
                let x = r(i, 3) * w + sin(t * (0.5 + depth) + r(i, 4) * 6) * (20 + depth * 30)
                let s = 6 + depth * 12
                let angle = Angle.radians(t * (0.6 + r(i, 5)) + r(i, 6) * 6)
                let c = colors[i % colors.count].opacity(0.55 + depth * 0.45)
                ctx.drawLayer { l in
                    l.translateBy(x: x, y: y)
                    l.rotate(by: rising ? .degrees(sin(t + Double(i)) * 12) : angle)
                    var p = Path()
                    switch scene {
                    case .hearts:
                        p.move(to: CGPoint(x: 0, y: s * 0.35))
                        p.addCurve(to: CGPoint(x: 0, y: -s * 0.25), control1: CGPoint(x: -s * 0.9, y: -s * 0.2), control2: CGPoint(x: -s * 0.35, y: -s * 0.85))
                        p.addCurve(to: CGPoint(x: 0, y: s * 0.35), control1: CGPoint(x: s * 0.35, y: -s * 0.85), control2: CGPoint(x: s * 0.9, y: -s * 0.2))
                    case .leaves:
                        p.move(to: CGPoint(x: 0, y: -s * 0.6))
                        p.addQuadCurve(to: CGPoint(x: 0, y: s * 0.6), control: CGPoint(x: s * 0.6, y: 0))
                        p.addQuadCurve(to: CGPoint(x: 0, y: -s * 0.6), control: CGPoint(x: -s * 0.6, y: 0))
                    default:
                        p.addEllipse(in: CGRect(x: -s * 0.35, y: -s * 0.55, width: s * 0.7, height: s * 1.1))
                    }
                    l.fill(p, with: .color(c))
                }
            }
        }
    }
}
