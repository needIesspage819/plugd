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
    let theme: PlugdTheme
    var style: WallStyle? = nil
    var variant: Int = 0

    var body: some View {
        let s = style ?? theme.wallStyle
        GeometryReader { geo in
            ZStack {
                switch s {
                case .mesh: MeshArt(theme: theme, variant: variant)
                case .aurora: AuroraArt(theme: theme, variant: variant, size: geo.size)
                case .orbs: OrbsArt(theme: theme, variant: variant, size: geo.size)
                case .waves: WavesArt(theme: theme, variant: variant)
                case .grid: GridArt(theme: theme, variant: variant)
                case .dusk: DuskArt(theme: theme, variant: variant, size: geo.size)
                case .minimal: MinimalArt(theme: theme, variant: variant, size: geo.size)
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
