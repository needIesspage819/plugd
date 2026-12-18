import SwiftUI

/// Small seeded random numbers so each wallpaper variant looks different but stays the same every time.
struct SeededRandom {
    private var state: UInt64
    init(seed: Int) { state = UInt64(truncatingIfNeeded: seed &* 2654435761 &+ 1013904223) | 1 }
    mutating func next() -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Double(state % 10_000) / 10_000
    }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}

/// Theme wallpaper art. Used for wallpapers, previews and widget backgrounds.
struct ThemeArt: View {
    /// Variant number for the Lock Screen wallpaper with the theme's floating object under the clock.
    static let objectLock = 9
    /// Object placed high so iOS's Lock Screen depth effect can lift it over the clock.
    static let objectDepth = 10
    /// objectDepth with a mock clock behind the object, for in-app previews only.
    static let objectDepthPreview = 11
    let theme: PlugdTheme
    var style: WallStyle? = nil
    var variant: Int = 0

    var body: some View {
        let s = style ?? theme.wallStyle
        GeometryReader { geo in
            // Decode only as many pixels as the tile shows at 3x (more when PhotoArt zooms in), so grids never decode full photos.
            let photoVariant: Int = theme.wallPhotos.count > variant ? 0 : variant
            let zoom: CGFloat = photoVariant == 0 ? 1 : 1.65
            let px: CGFloat = max(geo.size.width, geo.size.height) * 3 * zoom
            ZStack {
                if variant == ThemeArt.objectLock || variant == ThemeArt.objectDepth || variant == ThemeArt.objectDepthPreview, let obj = Cutouts.trimmed(theme, theme.objectSource.id == "heroSplash" ? 3 : 1) {
                    ObjectLockArt(theme: theme, object: obj, size: geo.size, depth: variant != ThemeArt.objectLock, clock: variant == ThemeArt.objectDepthPreview)
                } else if style == nil || style == theme.wallStyle, let img = theme.wallPhoto(variant, maxPixel: px) {
                    PhotoArt(image: img, theme: theme, variant: photoVariant)
                } else {
                switch s {
                case .mesh: MeshArt(theme: theme, variant: variant)
                case .aurora: AuroraArt(theme: theme, variant: variant, size: geo.size)
                case .orbs: OrbsArt(theme: theme, variant: variant, size: geo.size)
                case .waves: WavesArt(theme: theme, variant: variant)
                case .grid: GridArt(theme: theme, variant: variant)
                case .dusk: DuskArt(theme: theme, variant: variant, size: geo.size)
                case .minimal: MinimalArt(theme: theme, variant: variant, size: geo.size)
                case .snow: SnowArt(theme: theme, variant: variant)
                case .bokeh: BokehArt(theme: theme, variant: variant)
                case .stars: StarsArt(theme: theme, variant: variant)
                case .comic: ComicArt(theme: theme, variant: variant)
                case .blocks: BlocksArt(theme: theme, variant: variant)
                case .pixel: PixelArt(theme: theme, variant: variant)
                case .chaos: ChaosArt(theme: theme, variant: variant)
                case .doodle: DoodleArt(theme: theme, variant: variant)
                }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }
}

private struct MeshArt: View {
    let theme: PlugdTheme
    let variant: Int

    var body: some View {
        var rng = SeededRandom(seed: variant + 7)
        let j = { (v: Double) -> Float in Float(v) }
        let points: [SIMD2<Float>] = [
            [0, 0], [j(rng.range(0.3, 0.7)), 0], [1, 0],
            [0, j(rng.range(0.3, 0.7))], [j(rng.range(0.25, 0.75)), j(rng.range(0.25, 0.75))], [1, j(rng.range(0.3, 0.7))],
            [0, 1], [j(rng.range(0.3, 0.7)), 1], [1, 1],
        ]
        let c = theme.colors
        let order = [0, 1, 0, 2, 3, 1, 0, 2, 0]
        let shift = variant % 4
        let colors: [Color] = order.enumerated().map { i, k in
            if i == 4 { return theme.accent.opacity(0.85) }
            return c[(k + shift) % c.count]
        }
        return MeshGradient(width: 3, height: 3, points: points, colors: colors)
    }
}

private struct AuroraArt: View {
    let theme: PlugdTheme
    let variant: Int
    let size: CGSize

    var body: some View {
        var rng = SeededRandom(seed: variant + 31)
        let w = size.width, h = size.height
        let blobs: [(Color, CGFloat, CGFloat, CGFloat)] = [
            (theme.c2, rng.range(0.1, 0.6), rng.range(0.15, 0.45), 0.9),
            (theme.c3, rng.range(0.4, 0.9), rng.range(0.3, 0.6), 0.75),
            (theme.accent, rng.range(0.2, 0.8), rng.range(0.55, 0.85), 0.6),
        ].map { ($0.0, CGFloat($0.1), CGFloat($0.2), CGFloat($0.3)) }
        return ZStack {
            theme.base
            ForEach(0..<blobs.count, id: \.self) { i in
                let b = blobs[i]
                Ellipse()
                    .fill(b.0.opacity(theme.isDark ? 0.75 : 0.55))
                    .frame(width: w * b.3, height: h * 0.28)
                    .rotationEffect(.degrees(Double(i) * 18 - 20))
                    .position(x: w * b.1, y: h * b.2)
                    .blur(radius: min(w, h) * 0.14)
            }
        }
    }
}

private struct OrbsArt: View {
    let theme: PlugdTheme
    let variant: Int
    let size: CGSize

    var body: some View {
        var rng = SeededRandom(seed: variant + 101)
        let w = size.width, h = size.height
        let colors = [theme.c2, theme.c3, theme.accent, theme.c1]
        let orbs: [(Int, CGFloat, CGFloat, CGFloat)] = (0..<5).map { i in
            (i % colors.count, CGFloat(rng.range(0, 1)), CGFloat(rng.range(0, 1)), CGFloat(rng.range(0.25, 0.7)))
        }
        return ZStack {
            theme.base
            ForEach(0..<orbs.count, id: \.self) { i in
                let o = orbs[i]
                let d = min(w, h) * o.3 * 1.4
                Circle()
                    .fill(RadialGradient(colors: [colors[o.0].opacity(0.95), colors[o.0].opacity(0)],
                                         center: .center, startRadius: 0, endRadius: d / 2))
                    .frame(width: d, height: d)
                    .position(x: w * o.1, y: h * o.2)
            }
        }
    }
}

private struct WavesArt: View {
    let theme: PlugdTheme
    let variant: Int

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [theme.c0, theme.c1]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            let layers = [theme.c1, theme.c2, theme.accent, theme.c3]
            for (i, color) in layers.enumerated() {
                var path = Path()
                let baseY = size.height * (0.45 + 0.12 * Double(i))
                let amp = size.height * (0.035 + 0.01 * Double((i + variant) % 3))
                let freq = 1.2 + Double((i + variant) % 4) * 0.35
                let phase = Double(variant) * 0.9 + Double(i) * 1.3
                path.move(to: CGPoint(x: 0, y: size.height))
                var x = 0.0
                while x <= size.width {
                    let y = baseY + amp * sin(x / size.width * .pi * 2 * freq + phase)
                    path.addLine(to: CGPoint(x: x, y: y))
                    x += 4
                }
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.closeSubpath()
                ctx.fill(path, with: .color(color.opacity(0.55 + 0.1 * Double(i))))
            }
        }
    }
}

private struct GridArt: View {
    let theme: PlugdTheme
    let variant: Int

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let horizon = h * (0.52 + 0.04 * Double(variant % 3))
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [theme.c0, theme.c1, theme.c0]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            // Sun
            let r = w * 0.28
            let sunRect = CGRect(x: w / 2 - r, y: horizon - r * 1.35, width: r * 2, height: r * 2)
            ctx.fill(Path(ellipseIn: sunRect), with: .linearGradient(
                Gradient(colors: [theme.c3, theme.accent]), startPoint: CGPoint(x: 0, y: sunRect.minY), endPoint: CGPoint(x: 0, y: sunRect.maxY)))
            // Cut stripes through the sun
            for k in 0..<5 {
                let y = sunRect.midY + CGFloat(k) * r * 0.18
                ctx.fill(Path(CGRect(x: sunRect.minX, y: y, width: sunRect.width, height: 2 + CGFloat(k) * 1.6)), with: .color(theme.c0))
            }
            // Floor
            ctx.fill(Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)), with: .color(theme.c0))
            var lines = Path()
            let lineColor = theme.accent.opacity(0.85)
            var t = 0.0
            while t < 1.0 {
                let y = horizon + (h - horizon) * pow(t, 2.2)
                lines.move(to: CGPoint(x: 0, y: y)); lines.addLine(to: CGPoint(x: w, y: y))
                t += 0.07
            }
            let count = 14
            for i in 0...count {
                let fx = Double(i) / Double(count)
                lines.move(to: CGPoint(x: w / 2 + (fx - 0.5) * w * 0.25, y: horizon))
                lines.addLine(to: CGPoint(x: w / 2 + (fx - 0.5) * w * 3.2, y: h))
            }
            ctx.stroke(lines, with: .color(lineColor), lineWidth: 1.2)
        }
    }
}

private struct DuskArt: View {
    let theme: PlugdTheme
    let variant: Int
    let size: CGSize

    var body: some View {
        let w = size.width, h = size.height
        let sunY = h * (0.48 + 0.05 * Double(variant % 3))
        return ZStack {
            LinearGradient(colors: [theme.c0, theme.c1, theme.c2], startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(RadialGradient(colors: [theme.c3, theme.accent.opacity(0.7), .clear], center: .center, startRadius: 0, endRadius: w * 0.45))
                .frame(width: w * 0.9, height: w * 0.9)
                .position(x: w * (0.5 + 0.12 * Double((variant % 3) - 1)), y: sunY)
            // Layered hills
            ForEach(0..<3, id: \.self) { i in
                HillShape(seed: variant * 10 + i, height: 0.12 + 0.06 * Double(i))
                    .fill(theme.c0.opacity(0.55 + 0.2 * Double(i)))
                    .frame(width: w, height: h)
            }
        }
    }
}

private struct HillShape: Shape {
    let seed: Int
    let height: Double
    func path(in rect: CGRect) -> Path {
        var rng = SeededRandom(seed: seed)
        var p = Path()
        let top = rect.height * (1 - height - 0.25)
        p.move(to: CGPoint(x: 0, y: rect.height))
        p.addLine(to: CGPoint(x: 0, y: top + rect.height * rng.range(0, 0.06)))
        var x = 0.0
        while x < rect.width {
            let nx = x + rect.width * rng.range(0.18, 0.32)
            let ny = top + rect.height * rng.range(-0.05, 0.08)
            p.addQuadCurve(to: CGPoint(x: nx, y: ny), control: CGPoint(x: (x + nx) / 2, y: ny - rect.height * rng.range(0.02, 0.08)))
            x = nx
        }
        p.addLine(to: CGPoint(x: rect.width, y: rect.height))
        p.closeSubpath()
        return p
    }
}

private struct MinimalArt: View {
    let theme: PlugdTheme
    let variant: Int
    let size: CGSize

    var body: some View {
        let w = size.width, h = size.height
        return ZStack {
            theme.c0
            RadialGradient(colors: [theme.c1, theme.c0], center: UnitPoint(x: 0.3 + 0.2 * Double(variant % 3), y: 0.3), startRadius: 0, endRadius: max(w, h) * 0.8)
            Circle()
                .stroke(theme.c3.opacity(0.35), lineWidth: 1)
                .frame(width: w * 0.7, height: w * 0.7)
                .position(x: w * 0.5, y: h * 0.42)
            Rectangle()
                .fill(theme.c2.opacity(0.6))
                .frame(width: w * 0.32, height: 1)
                .position(x: w * 0.5, y: h * 0.75)
        }
    }
}

// MARK: - Scene art (drawn in code, no image files)

private func skyFill(_ ctx: inout GraphicsContext, _ size: CGSize, _ colors: [Color]) {
    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
        Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
}

private func pine(_ ctx: inout GraphicsContext, x: CGFloat, base: CGFloat, h: CGFloat, color: Color, snow: Color?) {
    let w = h * 0.55
    for k in 0..<3 {
        let top = base - h + CGFloat(k) * h * 0.26
        let bw = w * (0.55 + 0.22 * CGFloat(k))
        var p = Path()
        p.move(to: CGPoint(x: x, y: top))
        p.addLine(to: CGPoint(x: x - bw / 2, y: top + h * 0.42))
        p.addLine(to: CGPoint(x: x + bw / 2, y: top + h * 0.42))
        p.closeSubpath()
        ctx.fill(p, with: .color(color))
        if let snow {
            var cap = Path()
            cap.move(to: CGPoint(x: x, y: top))
            cap.addLine(to: CGPoint(x: x - bw * 0.16, y: top + h * 0.09))
            cap.addLine(to: CGPoint(x: x + bw * 0.16, y: top + h * 0.09))
            cap.closeSubpath()
            ctx.fill(cap, with: .color(snow))
        }
    }
    ctx.fill(Path(CGRect(x: x - w * 0.06, y: base - h * 0.08, width: w * 0.12, height: h * 0.1)), with: .color(color))
}

/// Night village in the snow: moon, pines, drifts and flakes.
struct SnowArt: View {
    let theme: PlugdTheme
    let variant: Int
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var rng = SeededRandom(seed: variant + 501)
            skyFill(&ctx, size, theme.isDark ? [theme.c0, theme.c1, theme.c1] : [theme.c1, theme.c0])
            let moon = CGPoint(x: w * rng.range(0.25, 0.75), y: h * rng.range(0.14, 0.26))
            let mr = w * 0.11
            ctx.fill(Path(ellipseIn: CGRect(x: moon.x - mr * 3, y: moon.y - mr * 3, width: mr * 6, height: mr * 6)),
                     with: .radialGradient(Gradient(colors: [theme.c3.opacity(0.35), .clear]), center: moon, startRadius: 0, endRadius: mr * 3))
            ctx.fill(Path(ellipseIn: CGRect(x: moon.x - mr, y: moon.y - mr, width: mr * 2, height: mr * 2)), with: .color(theme.c3.opacity(0.95)))
            let snowC = theme.isDark ? Color.white : Color.white
            // Back hills
            for layer in 0..<2 {
                var p = Path()
                let base = h * (0.70 + 0.07 * CGFloat(layer))
                p.move(to: CGPoint(x: 0, y: h))
                p.addLine(to: CGPoint(x: 0, y: base))
                var x: CGFloat = 0
                while x < w {
                    let nx = x + w * rng.range(0.25, 0.45)
                    p.addQuadCurve(to: CGPoint(x: nx, y: base + h * rng.range(-0.02, 0.02)), control: CGPoint(x: (x + nx) / 2, y: base - h * rng.range(0.03, 0.07)))
                    x = nx
                }
                p.addLine(to: CGPoint(x: w, y: h)); p.closeSubpath()
                ctx.fill(p, with: .color(snowC.opacity(layer == 0 ? 0.35 : 0.9)))
                // Trees on this ridge
                let count = layer == 0 ? 7 : 4
                for _ in 0..<count {
                    let tx = w * rng.range(0.02, 0.98)
                    let th = h * (layer == 0 ? rng.range(0.07, 0.11) : rng.range(0.12, 0.19))
                    pine(&ctx, x: tx, base: base + h * 0.015, h: th, color: theme.c2.mix(with: .black, by: layer == 0 ? 0.55 : 0.3), snow: snowC)
                }
            }
            // Flakes
            for _ in 0..<160 {
                let r = rng.range(0.6, 2.8)
                let p = CGPoint(x: w * rng.range(0, 1), y: h * rng.range(0, 1))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(rng.range(0.35, 0.95))))
            }
        }
    }
}

/// Soft out-of-focus holiday lights.
struct BokehArt: View {
    let theme: PlugdTheme
    let variant: Int
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var rng = SeededRandom(seed: variant + 611)
            skyFill(&ctx, size, [theme.c0, theme.c1])
            let colors = [theme.c2, theme.c3, theme.accent, .white]
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: w * 0.012))
                l.blendMode = .plusLighter
                for i in 0..<42 {
                    let r = w * rng.range(0.03, 0.12)
                    let p = CGPoint(x: w * rng.range(-0.05, 1.05), y: h * rng.range(0.0, 1.0))
                    let c = colors[i % colors.count]
                    l.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                           with: .radialGradient(Gradient(colors: [c.opacity(0.75), c.opacity(0.18)]), center: p, startRadius: 0, endRadius: r))
                }
            }
            // A sharp string of bulbs across the top
            var wire = Path()
            let y0 = h * 0.16
            wire.move(to: CGPoint(x: -10, y: y0))
            wire.addQuadCurve(to: CGPoint(x: w + 10, y: y0 - h * 0.02), control: CGPoint(x: w / 2, y: y0 + h * 0.09))
            ctx.stroke(wire, with: .color(.black.opacity(0.6)), lineWidth: 2)
            for i in 0..<9 {
                let t = (CGFloat(i) + 0.5) / 9
                let x = -10 + (w + 20) * t
                let y = (1 - t) * (1 - t) * y0 + 2 * (1 - t) * t * (y0 + h * 0.09) + t * t * (y0 - h * 0.02)
                let c = colors[i % 3]
                let b = CGRect(x: x - w * 0.018, y: y + 2, width: w * 0.036, height: w * 0.055)
                ctx.fill(Path(ellipseIn: b.insetBy(dx: -w * 0.03, dy: -w * 0.03)), with: .radialGradient(Gradient(colors: [c.opacity(0.6), .clear]), center: CGPoint(x: b.midX, y: b.midY), startRadius: 0, endRadius: w * 0.06))
                ctx.fill(Path(ellipseIn: b), with: .color(c))
            }
        }
    }
}

/// Starry sky with a moon and a mountain line.
struct StarsArt: View {
    let theme: PlugdTheme
    let variant: Int
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var rng = SeededRandom(seed: variant + 711)
            skyFill(&ctx, size, [theme.c0, theme.c1, theme.c2.opacity(0.9)])
            // Milky band
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: w * 0.08))
                l.rotate(by: .degrees(-28))
                l.fill(Path(ellipseIn: CGRect(x: -w * 0.4, y: h * 0.38, width: w * 1.9, height: h * 0.12)), with: .color(theme.c3.opacity(0.22)))
            }
            for _ in 0..<260 {
                let r = pow(rng.next(), 4) * 2.2 + 0.4
                let p = CGPoint(x: w * rng.range(0, 1), y: h * rng.range(0, 0.8))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(rng.range(0.4, 1))))
            }
            // Crescent moon
            let m = CGPoint(x: w * 0.72, y: h * 0.2), r = w * 0.09
            ctx.fill(Path(ellipseIn: CGRect(x: m.x - r, y: m.y - r, width: r * 2, height: r * 2)), with: .color(theme.accent))
            ctx.fill(Path(ellipseIn: CGRect(x: m.x - r * 0.55, y: m.y - r * 1.15, width: r * 2, height: r * 2)), with: .color(theme.c0.mix(with: theme.c1, by: 0.3)))
            // Mountains
            var p = Path()
            p.move(to: CGPoint(x: 0, y: h))
            var x: CGFloat = 0
            p.addLine(to: CGPoint(x: 0, y: h * 0.82))
            while x < w {
                let nx = x + w * rng.range(0.1, 0.22)
                p.addLine(to: CGPoint(x: (x + nx) / 2, y: h * rng.range(0.7, 0.8)))
                p.addLine(to: CGPoint(x: nx, y: h * rng.range(0.8, 0.86)))
                x = nx
            }
            p.addLine(to: CGPoint(x: w, y: h)); p.closeSubpath()
            ctx.fill(p, with: .color(theme.c0))
        }
    }
}

/// Comic book splash: rays, halftone dots and a sound-effect burst.
struct ComicArt: View {
    let theme: PlugdTheme
    let variant: Int
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            guard w.isFinite, h.isFinite, w > 0, h > 0 else { return }
            var rng = SeededRandom(seed: variant + 811)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.c2))
            let center = CGPoint(x: w * rng.range(0.35, 0.65), y: h * rng.range(0.32, 0.45))
            // Speed rays
            let rays = 28
            for i in 0..<rays where i % 2 == 0 {
                let a0 = Double(i) / Double(rays) * .pi * 2, a1 = Double(i + 1) / Double(rays) * .pi * 2
                var p = Path()
                p.move(to: center)
                p.addLine(to: CGPoint(x: center.x + cos(a0) * h * 1.2, y: center.y + sin(a0) * h * 1.2))
                p.addLine(to: CGPoint(x: center.x + cos(a1) * h * 1.2, y: center.y + sin(a1) * h * 1.2))
                p.closeSubpath()
                ctx.fill(p, with: .color(theme.c3.opacity(0.85)))
            }
            // Halftone dots, bigger toward the bottom
            let step = w / 22
            var y = step / 2
            var row = 0
            while step > 0, y < h, row < 600 {
                var x = (row.isMultiple(of: 2)) ? step / 2 : step
                let r = step * 0.42 * max(0, (y / h - 0.45) / 0.55)
                if r > 0.4 {
                    while x < w {
                        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(theme.c0.opacity(0.55)))
                        x += step
                    }
                }
                y += step
                row += 1
            }
            // Burst
            var burst = Path()
            let spikes = 14
            for i in 0..<(spikes * 2) {
                let a = Double(i) / Double(spikes * 2) * .pi * 2 - .pi / 2
                let rr = (i % 2 == 0 ? w * 0.42 : w * 0.27) * rng.range(0.9, 1.1)
                let pt = CGPoint(x: center.x + cos(a) * rr, y: center.y + sin(a) * rr * 0.82)
                if i == 0 { burst.move(to: pt) } else { burst.addLine(to: pt) }
            }
            burst.closeSubpath()
            ctx.fill(burst.offsetBy(dx: 7, dy: 9), with: .color(.black))
            ctx.fill(burst, with: .color(theme.accent))
            ctx.stroke(burst, with: .color(.black), style: StrokeStyle(lineWidth: max(3, w * 0.012), lineJoin: .round))
            let words = ["POW!", "ZAP!", "BOOM!", "WHAM!", "KRAK!"]
            let word = words[abs(variant) % words.count]
            ctx.drawLayer { l in
                l.translateBy(x: center.x, y: center.y)
                l.rotate(by: .degrees(-9))
                let f = Font.system(size: w * 0.15, weight: .black, design: .rounded).italic()
                l.draw(Text(word).font(f).foregroundColor(.black), at: CGPoint(x: 4, y: 5))
                l.draw(Text(word).font(f).foregroundColor(.white), at: .zero)
            }
            // Panel cuts
            for k in 0..<2 {
                var line = Path()
                let yy = h * (k == 0 ? 0.66 : 0.82)
                line.move(to: CGPoint(x: -10, y: yy + h * 0.03))
                line.addLine(to: CGPoint(x: w + 10, y: yy - h * 0.03))
                ctx.stroke(line, with: .color(.white), lineWidth: w * 0.03)
                ctx.stroke(line, with: .color(.black), lineWidth: w * 0.012)
            }
        }
    }
}

/// Blocky voxel world: grass, dirt, clouds and floating cubes.
struct BlocksArt: View {
    let theme: PlugdTheme
    let variant: Int
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var rng = SeededRandom(seed: variant + 911)
            let sky = theme.isDark ? [theme.c0, theme.c1] : [theme.c1, theme.c0]
            skyFill(&ctx, size, sky)
            let b = w / 9
            // Square clouds
            for _ in 0..<4 {
                let cx = w * rng.range(-0.1, 0.9), cy = h * rng.range(0.06, 0.4)
                for j in 0..<Int(rng.range(3, 6)) {
                    ctx.fill(Path(CGRect(x: cx + CGFloat(j) * b * 0.5, y: cy + (j % 2 == 0 ? 0 : -b * 0.25), width: b * 0.6, height: b * 0.4)), with: .color(.white.opacity(theme.isDark ? 0.18 : 0.85)))
                }
            }
            // Floating cubes (three faces)
            func cube(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ c: Color) {
                var top = Path(); top.move(to: CGPoint(x: x, y: y)); top.addLine(to: CGPoint(x: x + s, y: y - s * 0.5)); top.addLine(to: CGPoint(x: x + s * 2, y: y)); top.addLine(to: CGPoint(x: x + s, y: y + s * 0.5)); top.closeSubpath()
                var left = Path(); left.move(to: CGPoint(x: x, y: y)); left.addLine(to: CGPoint(x: x + s, y: y + s * 0.5)); left.addLine(to: CGPoint(x: x + s, y: y + s * 1.6)); left.addLine(to: CGPoint(x: x, y: y + s * 1.1)); left.closeSubpath()
                var right = Path(); right.move(to: CGPoint(x: x + s, y: y + s * 0.5)); right.addLine(to: CGPoint(x: x + s * 2, y: y)); right.addLine(to: CGPoint(x: x + s * 2, y: y + s * 1.1)); right.addLine(to: CGPoint(x: x + s, y: y + s * 1.6)); right.closeSubpath()
                ctx.fill(top, with: .color(c.mix(with: .white, by: 0.25)))
                ctx.fill(left, with: .color(c))
                ctx.fill(right, with: .color(c.mix(with: .black, by: 0.3)))
                for p in [top, left, right] { ctx.stroke(p, with: .color(.black.opacity(0.35)), lineWidth: 1.5) }
            }
            cube(w * 0.12, h * 0.42, b * 0.7, theme.accent)
            cube(w * 0.62, h * 0.33, b * 0.55, theme.c3)
            cube(w * 0.44, h * 0.5, b * 0.4, theme.c2)
            // Terrain columns
            var col = 0
            var x: CGFloat = 0
            var height = Int(rng.range(5, 8))
            while x < w {
                let top = h - CGFloat(height) * b
                for r in 0..<height {
                    let yy = top + CGFloat(r) * b
                    let rect = CGRect(x: x, y: yy, width: b, height: b)
                    let isGrass = r == 0
                    let c = isGrass ? theme.accent : theme.c2.mix(with: .black, by: 0.35 + 0.05 * Double(r % 2))
                    ctx.fill(Path(rect), with: .color(c))
                    if isGrass { ctx.fill(Path(CGRect(x: x, y: yy + b * 0.72, width: b, height: b * 0.28)), with: .color(theme.c2.mix(with: .black, by: 0.3))) }
                    ctx.fill(Path(CGRect(x: x + b * 0.2, y: yy + b * 0.25, width: b * 0.18, height: b * 0.18)), with: .color(.black.opacity(0.12)))
                    ctx.stroke(Path(rect), with: .color(.black.opacity(0.28)), lineWidth: 1)
                }
                x += b; col += 1
                height = max(3, min(9, height + Int(rng.range(-1.4, 1.6))))
            }
        }
    }
}

/// 8-bit sunset made of chunky pixels.
struct PixelArt: View {
    let theme: PlugdTheme
    let variant: Int
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            guard w.isFinite, h.isFinite, w > 0, h > 0 else { return }
            var rng = SeededRandom(seed: variant + 1011)
            let cols = 30
            let px = w / CGFloat(cols)
            let rowCount = ceil(h / px)
            // A transient zero-width or extreme proposal must not trap or draw thousands of rows.
            guard rowCount.isFinite, rowCount >= 1, rowCount <= 600 else { return }
            let rows = Int(rowCount)
            let bands = [theme.c0, theme.c1, theme.c2, theme.accent, theme.c3]
            let horizon = Int(Double(rows) * 0.62)
            let sun = (x: Double(cols) * rng.range(0.35, 0.65), y: Double(horizon) - 2, r: 6.5)
            var stars = Set<Int>()
            for _ in 0..<40 { stars.insert(Int(rng.range(0, Double(cols * horizon / 2)))) }
            var ridge: [Int] = []
            var hgt = Double(horizon) - 4
            for _ in 0..<cols { hgt = min(Double(horizon), max(Double(horizon) - 9, hgt + rng.range(-1.6, 1.6))); ridge.append(Int(hgt)) }
            for r in 0..<rows {
                for c in 0..<cols {
                    var color: Color
                    if r < horizon {
                        let band = min(bands.count - 2, r * (bands.count - 1) / horizon)
                        color = bands[band]
                        if stars.contains(r * cols + c) && r < horizon / 2 { color = .white }
                        let dx = Double(c) + 0.5 - sun.x, dy = Double(r) + 0.5 - sun.y
                        if dx * dx + dy * dy < sun.r * sun.r && !(r > Int(sun.y) - 3 && r % 2 == 0) { color = theme.c3 }
                        if r >= ridge[c] { color = theme.c0.mix(with: theme.c1, by: 0.4) }
                    } else {
                        // Water with sun reflection stripes
                        color = theme.c0.mix(with: theme.c1, by: 0.25)
                        if abs(Double(c) + 0.5 - sun.x) < Double(7 - (r - horizon) / 2) && (r + c) % 3 == 0 { color = theme.accent }
                    }
                    ctx.fill(Path(CGRect(x: CGFloat(c) * px, y: CGFloat(r) * px, width: px + 0.5, height: px + 0.5)), with: .color(color))
                }
            }
        }
    }
}

/// Loud meme sticker wall. Words and emoji, no characters from anywhere else.
struct ChaosArt: View {
    let theme: PlugdTheme
    let variant: Int
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var rng = SeededRandom(seed: variant + 1111)
            skyFill(&ctx, size, [theme.c1, theme.c2])
            // Glitch bars
            for _ in 0..<14 {
                let y = h * rng.range(0, 1)
                ctx.fill(Path(CGRect(x: 0, y: y, width: w, height: h * rng.range(0.003, 0.02))), with: .color([theme.c3, theme.accent, .white][Int(rng.range(0, 2.99))].opacity(0.35)))
            }
            let emoji = ["💀", "🔥", "😭", "🗿", "🧠", "‼️", "🤑", "👁️", "🚀", "🥶", "🍞", "😤"]
            for i in 0..<16 {
                let e = emoji[(i + variant) % emoji.count]
                let s = w * rng.range(0.09, 0.2)
                ctx.drawLayer { l in
                    l.translateBy(x: w * rng.range(0.05, 0.95), y: h * rng.range(0.05, 0.95))
                    l.rotate(by: .degrees(rng.range(-30, 30)))
                    l.draw(Text(e).font(.system(size: s)), at: .zero)
                }
            }
            let words = ["NO CAP", "AURA +9999", "BRUH", "W", "LOCKED IN", "SIGMA", "IT'S GIVING", "MAIN CHARACTER", "LOW BATTERY ARC", "SUS"]
            for i in 0..<7 {
                let word = words[(i * 3 + variant) % words.count]
                let fs = w * rng.range(0.07, 0.12)
                let bg = [theme.c3, theme.accent, .white, .black][i % 4]
                let fg: Color = (i % 4 == 3) ? theme.accent : .black
                ctx.drawLayer { l in
                    l.translateBy(x: w * rng.range(0.15, 0.85), y: h * (0.08 + 0.13 * Double(i)))
                    l.rotate(by: .degrees(rng.range(-14, 14)))
                    let t = l.resolve(Text(word).font(.system(size: fs, weight: .black, design: .default).width(.condensed)).foregroundColor(fg))
                    let sz = t.measure(in: CGSize(width: w * 2, height: 400))
                    let r = CGRect(x: -sz.width / 2 - 10, y: -sz.height / 2 - 4, width: sz.width + 20, height: sz.height + 8)
                    l.fill(Path(roundedRect: r.offsetBy(dx: 4, dy: 5), cornerRadius: 8), with: .color(.black.opacity(0.6)))
                    l.fill(Path(roundedRect: r, cornerRadius: 8), with: .color(bg))
                    l.stroke(Path(roundedRect: r, cornerRadius: 8), with: .color(.black), lineWidth: 3)
                    l.draw(t, at: .zero)
                }
            }
        }
    }
}

/// Sketchbook page: notebook lines and hand-drawn doodles.
struct DoodleArt: View {
    let theme: PlugdTheme
    let variant: Int
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var rng = SeededRandom(seed: variant + 1211)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.c0))
            var y = h * 0.08
            while y < h { ctx.fill(Path(CGRect(x: 0, y: y, width: w, height: 1)), with: .color(theme.c2.opacity(0.35))); y += h * 0.035 }
            ctx.fill(Path(CGRect(x: w * 0.12, y: 0, width: 1.5, height: h)), with: .color(theme.accent.opacity(0.45)))
            let ink = theme.c3
            func wobble(_ pts: [CGPoint]) -> Path {
                var p = Path(); p.move(to: pts[0])
                for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.x + rng.range(-1.5, 1.5), y: q.y + rng.range(-1.5, 1.5))) }
                return p
            }
            for i in 0..<14 {
                let c = CGPoint(x: w * rng.range(0.15, 0.9), y: h * rng.range(0.05, 0.95))
                let s = w * rng.range(0.05, 0.11)
                var pts: [CGPoint] = []
                switch i % 4 {
                case 0: // star
                    for k in 0...10 { let a = Double(k) / 10 * .pi * 2 - .pi / 2; let r = k % 2 == 0 ? s : s * 0.45; pts.append(CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)) }
                case 1: // heart
                    for k in 0...40 { let t = Double(k) / 40 * .pi * 2; pts.append(CGPoint(x: c.x + s * 0.06 * 16 * pow(sin(t), 3), y: c.y - s * 0.06 * (13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)))) }
                case 2: // spiral
                    for k in 0...60 { let t = Double(k) / 60 * .pi * 5; pts.append(CGPoint(x: c.x + cos(t) * s * t / 16, y: c.y + sin(t) * s * t / 16)) }
                default: // zigzag
                    for k in 0...6 { pts.append(CGPoint(x: c.x - s + CGFloat(k) * s / 3, y: c.y + (k % 2 == 0 ? -s * 0.3 : s * 0.3))) }
                }
                ctx.stroke(wobble(pts), with: .color(i % 3 == 0 ? theme.accent : ink), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            }
        }
    }
}



extension PlugdTheme {
    /// Like wallPhoto(_:), but decoded no bigger than maxPixel on its longest side (cached per size step).
    func wallPhoto(_ n: Int, maxPixel: CGFloat) -> UIImage? {
        let p = wallPhotos; guard !p.isEmpty else { return nil }
        return PhotoBank.image(p[((n % p.count) + p.count) % p.count], maxPixel: maxPixel)
    }
}

/// A user's own photo as wallpaper, with a soft shade so icons and the clock read on it.
struct PhotoArt: View {
    let image: UIImage
    let theme: PlugdTheme
    var variant: Int = 0
    var body: some View {
        GeometryReader { g in
            let zoom: CGFloat = variant == 0 ? 1 : 1.25 + CGFloat(variant % 3) * 0.2
            let dx: CGFloat = variant == 0 ? 0 : CGFloat([-0.12, 0.1, 0.0, 0.14][variant % 4]) * g.size.width
            let dy: CGFloat = variant == 0 ? 0 : CGFloat([0.08, -0.1, 0.12, -0.04][variant % 4]) * g.size.height
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: g.size.width, height: g.size.height)
                .scaleEffect(zoom)
                .offset(x: dx, y: dy)
                .frame(width: g.size.width, height: g.size.height)
                .clipped()
                .overlay(LinearGradient(colors: [.black.opacity(0.18), .clear, .black.opacity(0.32)], startPoint: .top, endPoint: .bottom))
        }
    }
}

/// Lock Screen clock style shared by the regular and object depth previews.
enum LockClock {
    private static let ink: [String: String] = [
        "kilnCourt": "4A302B",
        "citrusHour": "1D2513",
        "soundings": "101517",
        "paperWhite": "1C1C1C", "candyPop": "8A1C48", "nord": "2E3440", "loveLetter": "9F1239", "arctic": "0F3D7A",
        "lavenderHaze": "5B21B6", "sunsetDrive": "4A3550", "blockBuilder": "2D5A1B", "evergreen": "0B3D2E",
        "lavaLamp": "0B2E66", "catppuccin": "1E1E2E", "monoNoir": "111111", "matcha": "2F4A2A",
        "cherryBlossom": "6E1F3E", "solarized": "073642", "goldenHour": "5A2633", "catppuccinLatte": "4C4F69",
    ]
    // These stock scrapbook collages have dark header art, unlike their primary wallpapers.
    private static let lightOnScrapbook: Set<String> = [
        "matcha", "cherryBlossom", "lavenderHaze", "candyPop", "arctic", "loveLetter",
        "goldenHour", "blockBuilder", "catppuccinLatte", "solarized", "sunsetDrive",
        "lavaLamp", "evergreen",
    ]

    static func tinted(_ t: PlugdTheme, wallpaperVariant: Int = 0) -> Bool {
        let photos = t.wallPhotos
        if photos.indices.contains(wallpaperVariant), photos[wallpaperVariant].contains("_k"),
           lightOnScrapbook.contains(t.id) { return false }
        return ink[t.id] != nil
    }

    static func color(_ t: PlugdTheme, wallpaperVariant: Int = 0) -> Color {
        guard tinted(t, wallpaperVariant: wallpaperVariant), let hex = ink[t.id] else { return .white }
        return Color(hex: hex)
    }
    /// The clock sits lower than the date and can be over very different art. Only change
    /// the date on primary wallpapers where the original paired ink disappears.
    static func dateColor(_ t: PlugdTheme, wallpaperVariant: Int? = 0) -> Color {
        if wallpaperVariant == 0, let photo = t.wallPhotos.first {
            switch photo {
            case "b:alpine": return Color(hex: "162A42")
            case "b:catppuccinLatte", "b:monoNoir": return .white
            default: break
            }
        }
        return color(t, wallpaperVariant: wallpaperVariant ?? 0)
    }

    /// Each font gets its own clock weight, so themes don't all share one bold clock.
    static func weight(_ t: PlugdTheme) -> Font.Weight {
        switch t.font {
        case .serif: return .regular
        case .mono: return .medium
        case .rounded: return .heavy
        case .standard: return .bold
        }
    }
}

/// Lock Screen: the theme's wallpaper, soft and dim, with its real-photo object floating large under where the clock sits.
private struct ObjectLockArt: View {
    let theme: PlugdTheme
    let object: UIImage
    let size: CGSize
    var depth = false
    var clock = false
    var body: some View {
        let w = size.width, h = size.height
        let cy = depth ? 0.45 : 0.63, mh = depth ? 0.44 : 0.4, mw = depth ? 0.92 : 0.8
        ZStack {
            if let bg = theme.wallPhoto(0, maxPixel: max(w, h)) {  // 1x is plenty under a 22 pt blur
                Image(uiImage: bg).resizable().scaledToFill().frame(width: w, height: h).clipped().blur(radius: 22)
            } else {
                MeshArt(theme: theme, variant: 0)
            }
            LinearGradient(colors: [.black.opacity(0.15), .black.opacity(0.45)], startPoint: .top, endPoint: .bottom)
            Ellipse()
                .fill(RadialGradient(colors: [theme.accent.opacity(0.55), .clear], center: .center, startRadius: 2, endRadius: w * 0.55))
                .frame(width: w * 1.1, height: w * 0.9)
                .position(x: w / 2, y: h * cy)
                .blur(radius: 30)
            Ellipse().fill(.black.opacity(0.35)).frame(width: w * 0.5, height: w * 0.06).blur(radius: 12)
                .position(x: w / 2, y: h * cy + min(w * mw * object.size.height / max(object.size.width, 1), h * mh) / 2 + h * 0.02)
            if clock {
                Text("9:41")
                    .font(.system(size: w * 0.3, weight: LockClock.weight(theme), design: theme.fontDesign))
                    .foregroundStyle(LockClock.color(theme).opacity(0.92))
                    .position(x: w / 2, y: h * 0.21)
            }
            Image(uiImage: object).resizable().scaledToFit()
                .frame(maxWidth: w * mw, maxHeight: h * mh)
                .shadow(color: .black.opacity(0.4), radius: 18, y: 12)
                .position(x: w / 2, y: h * cy)
        }
        .frame(width: w, height: h)
    }
}
