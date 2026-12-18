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
                // Real wallpaper with a slow push-in (visible within a 3 s Live Photo); the effect plays on top.
                GeometryReader { g in
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: g.size.width, height: g.size.height)
                        .scaleEffect(1.07 + 0.025 * sin(t * 0.45))
                        .offset(x: sin(t * 0.3) * g.size.width * 0.012, y: cos(t * 0.37) * g.size.height * 0.006)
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
                        .scaleEffect(1.07 + 0.025 * sin(t * 0.45))
                        .offset(x: sin(t * 0.3) * g.size.width * 0.012, y: cos(t * 0.37) * g.size.height * 0.006)
                        .scaleEffect(1.035 + 0.02 * sin(t * 0.7), anchor: lift.anchor)
                        .offset(y: -g.size.height * 0.006 * (1 + sin(t * 0.7)))
                        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
                        .frame(width: g.size.width, height: g.size.height)
                        .clipped()
                }
            }
            if object, let obj = Cutouts.trimmed(theme, theme.appearanceID == "heroSplash" ? 3 : 1) {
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

    /// Positive remainder, for particles that wrap around the screen.
    static func wrap(_ v: Double, _ m: Double) -> Double { let x = v.truncatingRemainder(dividingBy: m); return x < 0 ? x + m : x }

    /// Soft round light: bright core fading out, so particles read as light, not flat dots.
    static func orb(_ ctx: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ c: Color, core: Double = 0.85) {
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(Gradient(stops: [.init(color: c, location: 0), .init(color: c.opacity(core), location: 0.45), .init(color: c.opacity(0), location: 1)]),
                                       center: p, startRadius: 0, endRadius: r))
    }

    static func draw(_ scene: LiveScene, theme th: PlugdTheme, t: Double, ctx: inout GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        // Sizes and speeds are tuned for a 393pt-wide phone; small tiles scale down so they match the full screen.
        let k: CGFloat = max(0.2, w / 393)
        let photo = th.hasPhotos
        switch scene {
        case .liquid:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])

        case .snowfall:
            bg(&ctx, size, skip: photo, th.isDark ? [th.c0, th.c1] : [th.c1, th.c0.mix(with: th.c2, by: 0.3)])
            glow(&ctx, CGPoint(x: w * 0.72, y: h * 0.16), w * 0.55, Color.white.opacity(photo ? 0.08 : 0.16))
            let wind = 14 * k
            // Three depths: far flakes small and slow, near ones big, soft and out of focus.
            func flakes(_ l: inout GraphicsContext, _ range: Range<Int>, _ d0: Double, _ d1: Double) {
                for i in range {
                    let depth = d0 + (d1 - d0) * r(i, 1)
                    let speed = (22 + depth * 70) * k
                    let rad = (0.7 + depth * 3.4) * k
                    let y = wrap(r(i, 2) * (h + 40) + t * speed, h + 40) - 20
                    let sway: Double = sin(t * (0.5 + depth * 0.6) + r(i, 4) * 6) * (6 + depth * 16) * k
                    let gust: Double = t * wind * (0.4 + depth)
                    let x = wrap(r(i, 3) * (w + 40) + gust + sway, w + 40) - 20
                    orb(&l, CGPoint(x: x, y: y), rad * 1.6, .white.opacity(0.45 + depth * 0.5), core: 0.7)
                }
            }
            flakes(&ctx, 0..<120, 0, 0.45)
            flakes(&ctx, 120..<170, 0.45, 0.8)
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: 2.5 * k))
                flakes(&l, 170..<186, 0.85, 1.6)
            }
            // Low mist instead of a drawn snow drift.
            ctx.fill(Path(CGRect(x: 0, y: h * 0.78, width: w, height: h * 0.22)),
                     with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(photo ? 0.12 : 0.22)]),
                                           startPoint: CGPoint(x: 0, y: h * 0.78), endPoint: CGPoint(x: 0, y: h)))

        case .holidayLights:
            // Out-of-focus fairy lights (bokeh), like a photo shot through a string of lights. No wires.
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            let palette = [th.c2, th.c3, th.accent, Color(hex: "FFD98A")]
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                l.addFilter(.blur(radius: 1.5 * k))
                for i in 0..<42 {
                    let depth = r(i, 1)
                    // Two loose sagging strands near the top, plus a few strays lower down.
                    let strand = i % 3 == 2 ? -1 : i % 3
                    let u = r(i, 2)
                    let stray: Double = 0.35 + 0.55 * r(i, 3)
                    let hang: Double = 0.08 + 0.16 * Double(max(0, strand)) + 0.08 * sin(u * .pi)
                    let baseY: Double = h * (strand < 0 ? stray : hang)
                    let drift: Double = sin(t * 0.35 + depth * 3) * (4 + 14 * depth) * k
                    let bob: Double = cos(t * 0.3 + Double(i)) * 3 * k
                    let px: Double = w * (u * 1.1 - 0.05) + drift
                    let p = CGPoint(x: px, y: baseY + bob)
                    let tw = 0.6 + 0.4 * sin(t * (0.9 + r(i, 4) * 1.6) + r(i, 5) * 6)
                    let c = palette[i % palette.count]
                    let rad = (8 + 30 * depth) * k
                    orb(&l, p, rad, c.opacity((0.28 + 0.3 * (1 - depth)) * tw), core: 0.75)
                }
            }
            // A few sharp glints in front.
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                for i in 50..<64 {
                    let tw = max(0, sin(t * (1.2 + r(i, 1)) + r(i, 2) * 6))
                    let p = CGPoint(x: r(i, 3) * w, y: h * (0.06 + 0.34 * r(i, 4)))
                    orb(&l, p, 5 * k, Color(hex: "FFE7A3").opacity(0.8 * tw))
                }
            }

        case .fireworks:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            let period = 2.6
            let colors = [th.c2, th.c3, th.accent, Color(hex: "FFF1D6")]
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                for b in 0..<4 {
                    let offset = Double(b) * period / 4
                    let cycle = floor((t + offset) / period)
                    let local = (t + offset) - cycle * period
                    let seed = Int(cycle) * 7 + b * 131
                    let cx = w * (0.18 + 0.64 * r(seed, 1)), cy = h * (0.14 + 0.3 * r(seed, 2))
                    let col = colors[Int(r(seed, 3) * 4) % 4]
                    if local < 0.55 {
                        // Rising shell with a short fading tail.
                        let p = local / 0.55
                        let ease = 1 - (1 - p) * (1 - p)
                        let y = h * 0.98 - (h * 0.98 - cy) * ease
                        var tail = Path(); tail.move(to: CGPoint(x: cx, y: y)); tail.addLine(to: CGPoint(x: cx, y: y + 26 * k))
                        l.stroke(tail, with: .linearGradient(Gradient(colors: [col.opacity(0.8), col.opacity(0)]),
                                                              startPoint: CGPoint(x: cx, y: y), endPoint: CGPoint(x: cx, y: y + 26 * k)), lineWidth: 1.6 * k)
                        orb(&l, CGPoint(x: cx, y: y), 3 * k, .white)
                    } else {
                        let p = (local - 0.55) / (period - 0.55)
                        let fade = max(0, 1 - p)
                        glow(&l, CGPoint(x: cx, y: cy), w * 0.32 * (0.4 + p), col.opacity(0.18 * fade * fade))
                        for s in 0..<54 {
                            let a = Double(s) / 54 * .pi * 2 + r(seed, 4)
                            let sp = w * (0.17 + 0.09 * r(seed + s, 5))
                            let d = sp * (1 - pow(1 - p, 3))
                            let d0 = sp * (1 - pow(1 - max(0, p - 0.06), 3))
                            let fall = h * 0.07 * p * p
                            let p1 = CGPoint(x: cx + cos(a) * d, y: cy + sin(a) * d + fall)
                            let p0 = CGPoint(x: cx + cos(a) * d0, y: cy + sin(a) * d0 + fall * 0.8)
                            // Sparks crackle as they die.
                            let crackle = p > 0.6 ? 0.5 + 0.5 * sin(t * 40 + Double(s) * 2.3) : 1
                            var streak = Path(); streak.move(to: p0); streak.addLine(to: p1)
                            l.stroke(streak, with: .color(col.opacity(0.7 * fade * crackle)), lineWidth: 1.4 * k)
                            orb(&l, p1, 2.6 * k * (0.5 + fade), Color.white.mix(with: col, by: 0.5).opacity(fade * crackle))
                        }
                    }
                }
            }

        case .aurora:
            bg(&ctx, size, skip: photo, [th.c0, th.c0, th.c1])
            if !photo {
                for i in 0..<120 {
                    let tw = 0.5 + 0.5 * sin(t * (1 + r(i, 1) * 2) + r(i, 2) * 9)
                    dot(&ctx, CGPoint(x: r(i, 3) * w, y: r(i, 4) * h * 0.7), (0.5 + r(i, 5) * 1.1) * k, .white.opacity(0.2 + 0.6 * tw))
                }
            }
            let bands = [th.c2, th.c3, th.accent]
            let strength = photo ? 0.32 : 0.6
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: w * 0.022))
                l.blendMode = .plusLighter
                let step: Double = 4 * k
                for (bi, c) in bands.enumerated() {
                    let base: CGFloat = h * CGFloat(0.3 + 0.09 * Double(bi))
                    var x = 0.0
                    while x <= w {
                        // Explicit types: mixed Double/CGFloat sums like these are slow to type-check.
                        let u: Double = x / Double(w)
                        let fb = Double(bi)
                        let wave: Double = sin(u * 4.5 + t * (0.3 + 0.08 * fb) + fb) * 0.05 + sin(u * 11 - t * 0.5) * 0.012
                        let y: CGFloat = base + CGFloat(wave) * h
                        let height: CGFloat = h * CGFloat(0.14 + 0.08 * sin(u * 7 + t * 0.45 + fb * 2))
                        // Rays shimmer along the curtain; the lower edge is brightest, like real aurora.
                        let ray: Double = 0.55 + 0.45 * sin(u * 70 + t * 1.6 + fb * 4) * sin(u * 23 - t * 0.7)
                        let rect = CGRect(x: x, y: y - height, width: step + 1, height: height * 1.08)
                        l.fill(Path(rect), with: .linearGradient(Gradient(stops: [
                            .init(color: c.opacity(0), location: 0), .init(color: c.opacity(strength * 0.5 * ray), location: 0.6),
                            .init(color: c.opacity(strength * ray), location: 0.9), .init(color: c.opacity(0), location: 1)]),
                            startPoint: CGPoint(x: x, y: rect.minY), endPoint: CGPoint(x: x, y: rect.maxY)))
                        x += step
                    }
                }
            }
            if !photo {
                // Dark horizon fade, no drawn hills.
                ctx.fill(Path(CGRect(x: 0, y: h * 0.72, width: w, height: h * 0.28)),
                         with: .linearGradient(Gradient(colors: [th.c0.opacity(0), th.c0]), startPoint: CGPoint(x: 0, y: h * 0.72), endPoint: CGPoint(x: 0, y: h * 0.95)))
            }

        case .fireflies:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                for i in 0..<40 {
                    let depth = r(i, 9)
                    let x = r(i, 1) * w + sin(t * (0.2 + r(i, 2) * 0.4) + r(i, 3) * 6) * w * 0.1
                    let y = h * (0.3 + 0.7 * r(i, 4)) + cos(t * (0.15 + r(i, 5) * 0.35) + r(i, 6) * 6) * h * 0.05
                    let pulse = pow(max(0, sin(t * (0.7 + r(i, 7) * 0.8) + r(i, 8) * 6)), 2)
                    let c = i % 3 == 0 ? th.accent : th.c3.mix(with: Color(hex: "E8FF9A"), by: 0.35)
                    glow(&l, CGPoint(x: x, y: y), (9 + 22 * depth) * k * (0.6 + 0.4 * pulse), c.opacity(0.5 * pulse))
                    orb(&l, CGPoint(x: x, y: y), (1.4 + depth * 1.6) * k, .white.mix(with: c, by: 0.4).opacity(0.25 + 0.75 * pulse))
                }
            }

        case .starfield:
            bg(&ctx, size, skip: photo, [th.c0, th.c1.mix(with: th.c0, by: 0.5)])
            let center = CGPoint(x: w / 2, y: h * 0.42)
            // Slower drift over a photo so it stays a background, not the subject.
            let speed = photo ? 0.06 : 0.12
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                for i in 0..<200 {
                    let z = 1 - wrap(r(i, 1) + t * speed, 1)
                    let a = r(i, 2) * .pi * 2
                    let spread = max(w, h) * 0.9
                    let d = spread * (0.02 / max(0.02, z))
                    let d2 = spread * (0.02 / max(0.02, z + 0.035))
                    let p1 = CGPoint(x: center.x + cos(a) * d, y: center.y + sin(a) * d)
                    let p2 = CGPoint(x: center.x + cos(a) * d2, y: center.y + sin(a) * d2)
                    var s = Path(); s.move(to: p2); s.addLine(to: p1)
                    let c = i % 5 == 0 ? th.accent : (i % 7 == 0 ? th.c3 : .white)
                    let near = 1 - z
                    l.stroke(s, with: .linearGradient(Gradient(colors: [c.opacity(0), c.opacity(min(1, near * 1.5))]), startPoint: p2, endPoint: p1),
                             style: StrokeStyle(lineWidth: (0.5 + near * 2.2) * k, lineCap: .round))
                }
            }

        case .rain:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            // City lights out of focus; only on plain backgrounds, a photo has its own.
            if !photo {
                ctx.drawLayer { l in
                    l.addFilter(.blur(radius: w * 0.02))
                    for i in 0..<26 {
                        let c = [th.c2, th.c3, th.accent][i % 3]
                        let flick = 0.75 + 0.25 * sin(t * (0.5 + r(i, 9)) + r(i, 8) * 5)
                        glow(&l, CGPoint(x: r(i, 1) * w, y: h * (0.55 + 0.4 * r(i, 2))), w * (0.05 + 0.07 * r(i, 3)), c.opacity(0.55 * flick))
                    }
                }
            }
            let slant = -0.12
            for i in 0..<150 {
                let depth = r(i, 1)
                let speed = (650 + depth * 600) * k
                let len = (12 + depth * 30) * k
                let y = wrap(r(i, 3) * (h + 100) + t * speed, h + 100) - 50
                let x = wrap(r(i, 4) * (w + 60) + y * slant, w + 60) - 30
                var s = Path(); s.move(to: CGPoint(x: x, y: y)); s.addLine(to: CGPoint(x: x + len * slant, y: y + len))
                ctx.stroke(s, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.14 + 0.32 * depth)]),
                                                    startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x + len * slant, y: y + len)),
                           lineWidth: (0.6 + 0.8 * depth) * k)
            }
            // Drops on the glass: dark rim, bright catch light, a few sliding down with a trail.
            for i in 0..<30 {
                let slides = i % 4 == 0
                let yy = slides ? wrap(t * (0.04 + r(i, 6) * 0.06) + r(i, 7), 1) : r(i, 7)
                let p = CGPoint(x: r(i, 8) * w, y: yy * h)
                let rad = (2 + r(i, 9) * 4.5) * k
                if slides {
                    var trail = Path(); trail.move(to: CGPoint(x: p.x, y: p.y - rad * 9)); trail.addLine(to: p)
                    ctx.stroke(trail, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.12)]),
                                                           startPoint: CGPoint(x: p.x, y: p.y - rad * 9), endPoint: p), lineWidth: rad * 0.6)
                }
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - rad, y: p.y - rad * 1.1, width: rad * 2, height: rad * 2.2)),
                         with: .radialGradient(Gradient(colors: [.white.opacity(0.04), .white.opacity(0.1), .black.opacity(0.22)]),
                                               center: CGPoint(x: p.x, y: p.y + rad * 0.2), startRadius: 0, endRadius: rad * 1.1))
                dot(&ctx, CGPoint(x: p.x - rad * 0.35, y: p.y - rad * 0.45), rad * 0.28, .white.opacity(0.55))
            }

        case .embers:
            bg(&ctx, size, skip: photo, [th.c0, th.c0, th.c1])
            glow(&ctx, CGPoint(x: w / 2, y: h * 1.05), w * 0.9, th.c2.opacity((photo ? 0.3 : 0.5) + 0.07 * sin(t * 2.3) + 0.04 * sin(t * 5.1)))
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                for i in 0..<80 {
                    let life = 3 + r(i, 1) * 4
                    let p = wrap((t + r(i, 2) * life) / life, 1)
                    let jitter: Double = sin(t * 1.1 + r(i, 4) * 6) * 16 + p * (r(i, 5) - 0.5) * 70
                    let x: CGFloat = CGFloat(r(i, 3)) * w + CGFloat(jitter) * k
                    let y = h * (1.02 - p * (0.55 + 0.4 * r(i, 6)))
                    let c = [th.accent, th.c3, Color(hex: "FFB45A")][i % 3]
                    let fade = (1 - p) * min(1, p * 8) * (0.65 + 0.35 * sin(t * 7 + Double(i)))
                    glow(&l, CGPoint(x: x, y: y), 7 * k, c.opacity(0.45 * fade))
                    orb(&l, CGPoint(x: x, y: y), (1.3 + r(i, 7) * 1.5) * k, Color.white.mix(with: c, by: 0.6).opacity(fade))
                }
            }

        case .lava:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            ctx.drawLayer { l in
                // Over a photo the wax goes see-through so the photo still shows.
                l.opacity = photo ? 0.5 : 1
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
                glow(&l, CGPoint(x: w / 2, y: 0), w * 0.6, th.c2.opacity(0.12))
            }

        case .petals, .leaves:
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            let colors: [Color] = scene == .leaves ? [th.c2, th.accent, th.c3] : [th.c3, th.accent, th.c2]
            // Near pieces go in a blurred layer (depth of field), far ones stay sharp.
            func pieces(_ g: inout GraphicsContext, _ range: Range<Int>, _ d0: Double, _ d1: Double) {
                for i in range {
                    let depth = d0 + (d1 - d0) * r(i, 1)
                    let speed = (22 + depth * 55) * k
                    let y = wrap(r(i, 2) * (h + 60) + t * speed, h + 60) - 30
                    let drift: Double = t * 10 * k * (0.5 + depth)
                    let sway: Double = sin(t * (0.5 + depth * 0.5) + r(i, 4) * 6) * (18 + depth * 30) * k
                    let x = wrap(r(i, 3) * (w + 40) + drift + sway, w + 40) - 20
                    let s = (7 + depth * 13) * k
                    let spin = t * (0.5 + r(i, 5)) + r(i, 6) * 6
                    let base = colors[i % colors.count]
                    g.drawLayer { l in
                        l.translateBy(x: x, y: y)
                        l.rotate(by: .radians(spin))
                        // Tumbling in 3D: squash one axis as it turns.
                        l.scaleBy(x: max(0.15, abs(cos(t * (0.9 + r(i, 7)) + r(i, 8) * 6))), y: 1)
                        var p = Path()
                        if scene == .leaves {
                            p.move(to: CGPoint(x: 0, y: -s * 0.6))
                            p.addQuadCurve(to: CGPoint(x: 0, y: s * 0.6), control: CGPoint(x: s * 0.62, y: -s * 0.05))
                            p.addQuadCurve(to: CGPoint(x: 0, y: -s * 0.6), control: CGPoint(x: -s * 0.62, y: s * 0.05))
                        } else {
                            p.move(to: CGPoint(x: 0, y: s * 0.5))
                            p.addCurve(to: CGPoint(x: -s * 0.12, y: -s * 0.5), control1: CGPoint(x: -s * 0.5, y: s * 0.2), control2: CGPoint(x: -s * 0.45, y: -s * 0.4))
                            p.addQuadCurve(to: CGPoint(x: s * 0.12, y: -s * 0.5), control: CGPoint(x: 0, y: -s * 0.36))
                            p.addCurve(to: CGPoint(x: 0, y: s * 0.5), control1: CGPoint(x: s * 0.45, y: -s * 0.4), control2: CGPoint(x: s * 0.5, y: s * 0.2))
                        }
                        let alpha = 0.6 + depth * 0.35
                        l.fill(p, with: .linearGradient(Gradient(colors: [base.mix(with: .white, by: 0.35).opacity(alpha), base.opacity(alpha)]),
                                                        startPoint: CGPoint(x: 0, y: -s * 0.6), endPoint: CGPoint(x: 0, y: s * 0.6)))
                        if scene == .leaves {
                            var rib = Path(); rib.move(to: CGPoint(x: 0, y: -s * 0.5)); rib.addLine(to: CGPoint(x: 0, y: s * 0.55))
                            l.stroke(rib, with: .color(.black.opacity(0.18)), lineWidth: max(0.5, s * 0.05))
                        }
                    }
                }
            }
            pieces(&ctx, 0..<30, 0, 0.6)
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: 2 * k))
                pieces(&l, 30..<40, 0.75, 1.4)
            }

        case .hearts:
            // Soft glowing hearts that rise and fade, like bokeh, not stickers.
            bg(&ctx, size, skip: photo, [th.c0, th.c1])
            let colors: [Color] = [th.c3, th.accent, th.c2]
            ctx.drawLayer { l in
                l.blendMode = .plusLighter
                for i in 0..<26 {
                    let depth = r(i, 1)
                    let speed = (18 + depth * 38) * k
                    let travel = wrap(r(i, 2) * (h + 80) + t * speed, h + 80)
                    let y = h + 40 - travel
                    let sway: Double = sin(t * (0.4 + depth * 0.4) + r(i, 4) * 6) * (14 + depth * 22)
                    let x: CGFloat = CGFloat(r(i, 3)) * w + CGFloat(sway) * k
                    let s = (9 + depth * 22) * k
                    let life = sin(.pi * travel / (h + 80))
                    let c = colors[i % colors.count]
                    l.drawLayer { g in
                        if depth > 0.7 { g.addFilter(.blur(radius: 3 * k)) }
                        g.opacity = (0.25 + 0.45 * (1 - depth * 0.5)) * life
                        g.translateBy(x: x, y: y)
                        g.rotate(by: .degrees(sin(t * 0.8 + Double(i)) * 10))
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: s * 0.35))
                        p.addCurve(to: CGPoint(x: 0, y: -s * 0.25), control1: CGPoint(x: -s * 0.9, y: -s * 0.2), control2: CGPoint(x: -s * 0.35, y: -s * 0.85))
                        p.addCurve(to: CGPoint(x: 0, y: s * 0.35), control1: CGPoint(x: s * 0.35, y: -s * 0.85), control2: CGPoint(x: s * 0.9, y: -s * 0.2))
                        g.fill(p, with: .radialGradient(Gradient(colors: [Color.white.mix(with: c, by: 0.55), c, c.opacity(0.35)]),
                                                        center: CGPoint(x: -s * 0.15, y: -s * 0.25), startRadius: 0, endRadius: s * 0.8))
                    }
                }
            }
        }
    }
}
