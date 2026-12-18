import SwiftUI

// Live motion for widgets.
//
// A widget is normally a still picture that changes only when its timeline moves on. One thing WidgetKit
// does animate by itself, every frame, is a clock hand: `_clockHandRotationEffect` turns a view a full
// circle over a fixed period, live on the Home Screen, with no timeline reloads and no battery cost from us.
// Everything here is built on that one effect:
//
// - `LiveSpin`: a view that turns forever (a record on a turntable, a fan, a clock's second hand).
// - `LiveDrift`: sprites that move across a window in a straight-looking line (fish swimming, snow falling,
//   hearts rising, clouds drifting). They ride on the rim of a huge turning wheel whose centre sits far
//   outside the window, so the short piece of rim you see is nearly straight. Many copies sit around the rim,
//   so there is always something passing by.
//
// Plugd is sideloaded, not on the App Store, so using this underscored SwiftUI effect is fine. If a future iOS
// stops animating it, the views simply stand still and still look right.

enum LivePeriod {
    case seconds(TimeInterval)
    case secondHand, minuteHand, hourHand
}

extension View {
    /// Turns the view a full circle once per `period`, animated live by the system (also inside widgets).
    @ViewBuilder
    func liveRotation(_ period: LivePeriod, anchor: UnitPoint = .center) -> some View {
        #if LIVE_CLOCK
        // Only in the widgets built with Xcode 16: no Xcode 26 SDK has this effect any more.
        switch period {
        case .seconds(let t): _clockHandRotationEffect(.custom(t), in: .current, anchor: anchor)
        case .secondHand: _clockHandRotationEffect(.secondHand, in: .current, anchor: anchor)
        case .minuteHand: _clockHandRotationEffect(.minuteHand, in: .current, anchor: anchor)
        case .hourHand: _clockHandRotationEffect(.hourHand, in: .current, anchor: anchor)
        }
        #else
        // Xcode 26 build: still. Clock faces use TickHand instead, which ticks live.
        self
        #endif
    }
}

/// A view that keeps turning, like a record or a fan.
struct LiveSpin<Content: View>: View {
    var period: TimeInterval
    @ViewBuilder var content: Content
    var body: some View { content.liveRotation(.seconds(period)) }
}

/// A gentle hover: the view circles a few points round where it sits and stays upright, so a sticker
/// looks like it floats over the Home Screen. Two clock-hand turns at the same period cancel out the spin:
/// the inner one runs backwards (mirror, turn, mirror back), the outer one carries the offset round.
struct LiveFloat<Content: View>: View {
    var radius: CGFloat = 4
    var period: TimeInterval = 8
    @ViewBuilder var content: Content
    var body: some View {
        content
            .scaleEffect(x: -1, y: 1).liveRotation(.seconds(period)).scaleEffect(x: -1, y: 1)
            .offset(x: radius)
            .liveRotation(.seconds(period))
    }
}

/// Sprites drifting across a window in one direction, live.
struct LiveDrift: View {
    enum Direction { case right, left, down, up }

    var sprites: [UIImage]
    var direction: Direction = .right
    /// Seconds for one sprite to cross the window, roughly.
    var crossing: TimeInterval = 14
    /// Sprite size as a fraction of the window's shorter side.
    var size: ClosedRange<Double> = 0.14...0.2
    /// How many lanes (rings) to stack across the window, and where they sit (0 = one edge, 1 = the other).
    var lanes: [Double] = [0.25, 0.55, 0.8]
    /// About how many sprites per lane are in view at once.
    var perLane = 2
    var seed = 0
    /// Sprites face right (fish); they are mirrored when drifting left.
    var faceAlong = true
    var opacity: Double = 1

    var body: some View {
        GeometryReader { g in
            let W = g.size.width, H = g.size.height
            let along = (direction == .right || direction == .left) ? W : H     // length of the path we see
            let across = (direction == .right || direction == .left) ? H : W
            if W.isFinite, H.isFinite, W > 0, H > 0 {
                ZStack {
                    ForEach(Array(lanes.enumerated()), id: \.offset) { li, lane in
                        ring(li, lane: lane, along: along, across: across, W: W, H: H)
                    }
                }
                .frame(width: W, height: H)
                .clipped()
            }
        }
    }

    /// One wheel. Its rim passes through the window along the lane; `copies` sprites sit evenly round the rim,
    /// so about `perLane` of them are in view at once.
    private func ring(_ li: Int, lane: Double, along: CGFloat, across: CGFloat, W: CGFloat, H: CGFloat) -> some View {
        let radiusRatio: CGFloat = 3.2                               // big wheel: the visible arc is almost straight
        let R = along * radiusRatio
        let visibleAngle = 1 / Double(radiusRatio)                   // along / R, without dividing provisional dimensions
        let copies = max(6, Int((2 * .pi / visibleAngle).rounded()) * perLane)
        let period = crossing * 2 * .pi / visibleAngle * (1 + 0.17 * Double((li + seed) % 3))
        let D = R * 2
        // Where the wheel's centre sits so its rim runs along the lane in the right direction (clockwise turn).
        let laneAcross = across * lane
        let centre: CGPoint = {
            switch direction {
            case .right: return CGPoint(x: W / 2, y: laneAcross + R)     // top of the wheel moves right
            case .left:  return CGPoint(x: W / 2, y: laneAcross - R)     // bottom moves left
            case .down:  return CGPoint(x: laneAcross - R, y: H / 2)     // right side moves down
            case .up:    return CGPoint(x: laneAcross + R, y: H / 2)     // left side moves up
            }
        }()
        // Angle (from straight up, clockwise) of the rim point that sits in the window.
        let base: Double = { switch direction { case .right: return 0; case .down: return .pi / 2; case .left: return .pi; case .up: return -.pi / 2 } }()
        let short = min(W, H)
        return ZStack {
            ForEach(0..<copies, id: \.self) { k in
                sprite(k, li: li, copies: copies, base: base, R: R, short: short, across: across)
            }
        }
        .frame(width: D, height: D)
        .liveRotation(.seconds(period))
        .position(x: centre.x, y: centre.y)
        .opacity(opacity)
    }

    @ViewBuilder
    private func sprite(_ k: Int, li: Int, copies: Int, base: Double, R: CGFloat, short: CGFloat, across: CGFloat) -> some View {
        let step: Double = 2 * Double.pi * Double(k) / Double(copies)
        let j7: Int = li * 7 + seed
        let jitter: Double = Double(j7 % 5) * 0.05
        let a: Double = base + step + jitter
        let k37: Int = k * 37
        let l11: Int = li * 11
        let s5: Int = seed * 5
        let pick: Int = (k37 + l11 + s5) % 100
        let r: Double = Double(pick) / 100
        let lo: Double = size.lowerBound
        let span: Double = size.upperBound - lo
        let frac: Double = lo + span * r
        let s: CGFloat = short * CGFloat(frac)
        let k13: Int = (k * 13 + li) % 9
        let w0: Double = (Double(k13) - 4) / 4
        let acr: Double = Double(across)
        let wob: Double = w0 * acr * 0.05
        let r0: Double = Double(R)
        let rr: Double = r0 + wob
        let x: Double = r0 + rr * sin(a)
        let y: Double = r0 - rr * cos(a)
        let flip: CGFloat = (faceAlong && direction == .left) ? -1 : 1
        if !sprites.isEmpty {
            let idx: Int = (k + li + seed) % sprites.count
            Image(uiImage: sprites[idx]).resizable().scaledToFit()
                .frame(width: s, height: s)
                .scaleEffect(x: flip, y: 1)
                .rotationEffect(.radians(a - base))
                .position(x: x, y: y)
        }
    }
}

/// Soft round particles (snow, bubbles, dust, embers) made once and shared.
enum LiveParticles {
    static let snow: [UIImage] = [flake(0.9), flake(0.7), flake(1.0)]
    static let bubbles: [UIImage] = [bubble()]
    static let embers: [UIImage] = [flake(1.0, colour: UIColor(red: 1, green: 0.62, blue: 0.25, alpha: 1))]

    static func flake(_ a: CGFloat, colour: UIColor = .white) -> UIImage {
        let s: CGFloat = 32
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { c in
            let ctx = c.cgContext
            let cs = CGColorSpaceCreateDeviceRGB()
            let colors = [colour.withAlphaComponent(a).cgColor, colour.withAlphaComponent(0).cgColor] as CFArray
            let mid = CGPoint(x: s / 2, y: s / 2)
            // A faint dark halo first, so white flakes still read on snow, clouds and pale photos.
            let halo = [UIColor.black.withAlphaComponent(0.22).cgColor, UIColor.black.withAlphaComponent(0).cgColor] as CFArray
            if let gr = CGGradient(colorsSpace: cs, colors: halo, locations: [0.35, 1]) {
                ctx.drawRadialGradient(gr, startCenter: mid, startRadius: 0, endCenter: mid, endRadius: s / 2, options: [])
            }
            if let gr = CGGradient(colorsSpace: cs, colors: colors, locations: [0.3, 1]) {
                ctx.drawRadialGradient(gr, startCenter: mid, startRadius: 0, endCenter: mid, endRadius: s * 0.36, options: [])
            }
        }
    }

    static let hearts: [UIImage] = [heart(UIColor(red: 1, green: 0.32, blue: 0.45, alpha: 1)), heart(UIColor(red: 1, green: 0.62, blue: 0.7, alpha: 1))]
    static let petals: [UIImage] = [petal(UIColor(red: 1, green: 0.74, blue: 0.82, alpha: 1)), petal(UIColor(red: 1, green: 0.86, blue: 0.9, alpha: 1))]
    static let leaves: [UIImage] = [petal(UIColor(red: 0.93, green: 0.45, blue: 0.16, alpha: 1)), petal(UIColor(red: 0.82, green: 0.28, blue: 0.12, alpha: 1)), petal(UIColor(red: 0.95, green: 0.68, blue: 0.2, alpha: 1))]
    static let fireflies: [UIImage] = [glow(UIColor(red: 0.85, green: 1, blue: 0.45, alpha: 1))]
    static let sparkles: [UIImage] = [glow(UIColor(red: 1, green: 0.86, blue: 0.5, alpha: 1)), glow(.white)]
    static let neon: [UIImage] = [glow(UIColor(red: 1, green: 0.3, blue: 0.85, alpha: 1)), glow(UIColor(red: 0.3, green: 0.9, blue: 1, alpha: 1))]

    /// A falling raindrop streak, fading in from its tail.
    static let rain: [UIImage] = [0.55, 0.38].map { a in
        UIGraphicsImageRenderer(size: CGSize(width: 14, height: 64)).image { c in
            let ctx = c.cgContext
            ctx.setLineCap(.round); ctx.setLineWidth(1.6)
            let cols = [UIColor.white.withAlphaComponent(0).cgColor, UIColor.white.withAlphaComponent(a).cgColor] as CFArray
            ctx.move(to: CGPoint(x: 9, y: 2)); ctx.addLine(to: CGPoint(x: 5, y: 62)); ctx.replacePathWithStrokedPath(); ctx.clip()
            if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 1]) {
                ctx.drawLinearGradient(gr, start: CGPoint(x: 7, y: 0), end: CGPoint(x: 7, y: 64), options: [])
            }
        }
    }

    /// A soft drifting cloud: a few overlapping blurred puffs.
    static let cloud: [UIImage] = [0, 1].map { v in
        UIGraphicsImageRenderer(size: CGSize(width: 160, height: 80)).image { c in
            let ctx = c.cgContext, cs = CGColorSpaceCreateDeviceRGB()
            let puffs: [(CGFloat, CGFloat, CGFloat)] = v == 0
                ? [(40, 50, 26), (72, 40, 32), (108, 46, 28), (128, 54, 20)]
                : [(34, 52, 22), (64, 44, 28), (96, 38, 30), (124, 50, 24)]
            for (x, y, r) in puffs {
                let cols = [UIColor.white.withAlphaComponent(0.5).cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
                if let gr = CGGradient(colorsSpace: cs, colors: cols, locations: [0.2, 1]) {
                    ctx.drawRadialGradient(gr, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
                }
            }
        }
    }

    /// A soft upright band of light that sweeps across neon tubes.
    static let sweep: [UIImage] = [UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { c in
        let cols = [UIColor.white.withAlphaComponent(0).cgColor, UIColor.white.withAlphaComponent(0.75).cgColor,
                    UIColor.white.withAlphaComponent(0).cgColor] as CFArray
        if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0.38, 0.5, 0.62]) {
            c.cgContext.drawLinearGradient(gr, start: .zero, end: CGPoint(x: 64, y: 0), options: [])
        }
    }]

    /// An 8-bit coin, drawn as hard 6-point pixels so it stays crisp when scaled.
    static let coins: [UIImage] = [{
        let rows = ["..oooo..", ".oywyyo.", "oywyyydo", "oywyyydo", "oyyyyddo", "oyyyyddo", ".oyyddo.", "..oooo.."]
        let px: CGFloat = 6
        let col: [Character: UIColor] = ["o": UIColor(red: 0.45, green: 0.28, blue: 0.02, alpha: 1),
                                         "y": UIColor(red: 1, green: 0.78, blue: 0.2, alpha: 1),
                                         "w": UIColor(red: 1, green: 0.96, blue: 0.72, alpha: 1),
                                         "d": UIColor(red: 0.86, green: 0.58, blue: 0.1, alpha: 1)]
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: px * 8, height: px * 8), format: f).image { c in
            for (y, r) in rows.enumerated() {
                for (x, ch) in r.enumerated() {
                    guard let u = col[ch] else { continue }
                    u.setFill(); c.fill(CGRect(x: CGFloat(x) * px, y: CGFloat(y) * px, width: px, height: px))
                }
            }
        }
    }()]

    /// The bright band that rolls down an old TV picture.
    static let scanBar: [UIImage] = [UIGraphicsImageRenderer(size: CGSize(width: 96, height: 14)).image { c in
        let cols = [UIColor.white.withAlphaComponent(0).cgColor, UIColor.white.withAlphaComponent(0.16).cgColor,
                    UIColor.white.withAlphaComponent(0).cgColor] as CFArray
        if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 0.5, 1]) {
            c.cgContext.drawLinearGradient(gr, start: .zero, end: CGPoint(x: 0, y: 14), options: [])
        }
    }]

    /// Lava-lamp wax: a soft white disc, melted into its neighbours by a blur + contrast threshold.
    static let lava: [UIImage] = [{
        let s: CGFloat = 48
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { c in
            let ctx = c.cgContext, mid = CGPoint(x: s / 2, y: s / 2)
            let cols = [UIColor.white.cgColor, UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 0.6, 1]) {
                ctx.drawRadialGradient(gr, startCenter: mid, startRadius: 0, endCenter: mid, endRadius: s / 2, options: [])
            }
        }
    }()]

    /// Soft out-of-focus light (bokeh): a bright core in a wide glow.
    static func glow(_ colour: UIColor) -> UIImage {
        let s: CGFloat = 40
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { c in
            let ctx = c.cgContext, mid = CGPoint(x: s / 2, y: s / 2)
            let cols = [UIColor.white.withAlphaComponent(0.95).cgColor, colour.withAlphaComponent(0.8).cgColor,
                        colour.withAlphaComponent(0.25).cgColor, colour.withAlphaComponent(0).cgColor] as CFArray
            if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 0.12, 0.35, 1]) {
                ctx.drawRadialGradient(gr, startCenter: mid, startRadius: 0, endCenter: mid, endRadius: s / 2, options: [])
            }
        }
    }

    /// A glowing, slightly soft heart, like a heart-shaped bokeh light.
    static func heart(_ colour: UIColor) -> UIImage {
        let s: CGFloat = 48
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { c in
            let ctx = c.cgContext
            let p = UIBezierPath()
            let w = s * 0.62, x0 = (s - w) / 2, y0 = s * 0.26
            p.move(to: CGPoint(x: s / 2, y: y0 + w * 0.92))
            p.addCurve(to: CGPoint(x: x0, y: y0 + w * 0.3), controlPoint1: CGPoint(x: s / 2 - w * 0.2, y: y0 + w * 0.72), controlPoint2: CGPoint(x: x0, y: y0 + w * 0.58))
            p.addArc(withCenter: CGPoint(x: x0 + w * 0.25, y: y0 + w * 0.26), radius: w * 0.25, startAngle: .pi * 1.05, endAngle: 0, clockwise: true)
            p.addArc(withCenter: CGPoint(x: x0 + w * 0.75, y: y0 + w * 0.26), radius: w * 0.25, startAngle: .pi, endAngle: -0.05 * .pi, clockwise: true)
            p.addCurve(to: CGPoint(x: s / 2, y: y0 + w * 0.92), controlPoint1: CGPoint(x: x0 + w, y: y0 + w * 0.58), controlPoint2: CGPoint(x: s / 2 + w * 0.2, y: y0 + w * 0.72))
            p.close()
            ctx.setShadow(offset: .zero, blur: s * 0.18, color: colour.withAlphaComponent(0.9).cgColor)
            colour.withAlphaComponent(0.9).setFill(); p.fill()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            ctx.saveGState(); p.addClip()
            let cols = [UIColor.white.withAlphaComponent(0.55).cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 1]) {
                ctx.drawRadialGradient(gr, startCenter: CGPoint(x: x0 + w * 0.3, y: y0 + w * 0.25), startRadius: 0,
                                       endCenter: CGPoint(x: x0 + w * 0.3, y: y0 + w * 0.25), endRadius: w * 0.5, options: [])
            }
            ctx.restoreGState()
        }
    }

    /// A soft curled petal or leaf: an almond shape with a light-to-deep gradient and a faint centre vein.
    static func petal(_ colour: UIColor) -> UIImage {
        let s: CGFloat = 40
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { c in
            let ctx = c.cgContext
            ctx.translateBy(x: s / 2, y: s / 2); ctx.rotate(by: -0.6); ctx.translateBy(x: -s / 2, y: -s / 2)
            let p = UIBezierPath()
            p.move(to: CGPoint(x: s * 0.5, y: s * 0.12))
            p.addQuadCurve(to: CGPoint(x: s * 0.5, y: s * 0.88), controlPoint: CGPoint(x: s * 0.9, y: s * 0.45))
            p.addQuadCurve(to: CGPoint(x: s * 0.5, y: s * 0.12), controlPoint: CGPoint(x: s * 0.12, y: s * 0.55))
            ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: UIColor.black.withAlphaComponent(0.3).cgColor)
            colour.setFill(); p.fill()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            ctx.saveGState(); p.addClip()
            var h: CGFloat = 0, sa: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            colour.getHue(&h, saturation: &sa, brightness: &b, alpha: &a)
            let deep = UIColor(hue: h, saturation: min(1, sa * 1.3), brightness: b * 0.72, alpha: 1)
            let cols = [UIColor.white.withAlphaComponent(0.45).cgColor, UIColor.white.withAlphaComponent(0).cgColor, deep.withAlphaComponent(0.6).cgColor] as CFArray
            if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 0.45, 1]) {
                ctx.drawLinearGradient(gr, start: CGPoint(x: s * 0.3, y: s * 0.2), end: CGPoint(x: s * 0.7, y: s * 0.9), options: [])
            }
            let v = UIBezierPath(); v.move(to: CGPoint(x: s * 0.5, y: s * 0.16)); v.addQuadCurve(to: CGPoint(x: s * 0.5, y: s * 0.84), controlPoint: CGPoint(x: s * 0.56, y: s * 0.5))
            deep.withAlphaComponent(0.35).setStroke(); v.lineWidth = 0.8; v.stroke()
            ctx.restoreGState()
        }
    }

    static func bubble() -> UIImage {
        let s: CGFloat = 32
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { c in
            let r = CGRect(x: 3, y: 3, width: s - 6, height: s - 6)
            UIColor.white.withAlphaComponent(0.75).setStroke()
            let p = UIBezierPath(ovalIn: r); p.lineWidth = 2; p.stroke()
            UIColor.white.withAlphaComponent(0.7).setFill()
            UIBezierPath(ovalIn: CGRect(x: 9, y: 8, width: 7, height: 5)).fill()
        }
    }
}


/// A theme's own drifting particles, laid over its floating objects: hearts for Love Letter, snow for winter,
/// embers for fire, petals for blossom, fireflies for forests. Themes without one get nothing.
struct LiveAmbient: View {
    let theme: PlugdTheme
    var strength: Double = 1

    struct Kind { let sprites: [UIImage]; let direction: LiveDrift.Direction; let crossing: TimeInterval; let size: ClosedRange<Double>; let opacity: Double }

    static func kind(_ id: String) -> Kind? {
        switch id {
        case "loveLetter", "crush":
            return Kind(sprites: LiveParticles.hearts, direction: .up, crossing: 13, size: 0.07...0.12, opacity: 0.85)
        case "cherryBlossom", "sakuraNight", "bloom", "rosePineDawn":
            return Kind(sprites: LiveParticles.petals, direction: .down, crossing: 12, size: 0.06...0.1, opacity: 0.9)
        case "maple", "harvest", "pumpkinNight", "gruvbox":
            return Kind(sprites: LiveParticles.leaves, direction: .down, crossing: 12, size: 0.07...0.11, opacity: 0.9)
        case "northPole", "alpine", "arctic", "citySnow", "frostbite", "skiLodge", "candyCane", "gingerbread", "hotCocoa", "evergreen", "nord":
            return Kind(sprites: LiveParticles.snow, direction: .down, crossing: 9, size: 0.035...0.06, opacity: 1)
        case "campfire", "ember", "volcano", "goldenHour":
            return Kind(sprites: LiveParticles.embers, direction: .up, crossing: 8, size: 0.03...0.055, opacity: 1)
        case "forest", "everforest", "rainforest", "silentNight", "nightOwl":
            return Kind(sprites: LiveParticles.fireflies, direction: .right, crossing: 18, size: 0.06...0.1, opacity: 0.85)
        case "oceanDeep", "jellyfish", "koiPond", "poolDay", "tropical":
            return Kind(sprites: LiveParticles.bubbles, direction: .up, crossing: 9, size: 0.03...0.06, opacity: 0.8)
        case "rainyDay", "thunder", "villainHour", "haunt":
            return Kind(sprites: LiveParticles.rain, direction: .down, crossing: 1.4, size: 0.12...0.18, opacity: 0.6)
        case "twinkle", "goldRush", "milkyWay", "deepSpace", "borealis", "midnightGlass", "countdown":
            return Kind(sprites: LiveParticles.sparkles, direction: .left, crossing: 24, size: 0.045...0.08, opacity: 0.8)
        case "tokyoNeon", "neonVolt", "synthwave84", "vaporwave", "cyberRed":
            return Kind(sprites: LiveParticles.neon, direction: .up, crossing: 14, size: 0.03...0.05, opacity: 0.7)
        default: return nil
        }
    }

    var body: some View {
        if let k = Self.kind(theme.objectSource.id) {
            LiveDrift(sprites: k.sprites, direction: k.direction, crossing: k.crossing, size: k.size,
                      lanes: [0.12, 0.34, 0.62, 0.88], perLane: 1, seed: theme.appearanceID.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 7, faceAlong: false,
                      opacity: k.opacity * strength)
                .allowsHitTesting(false)
        }
    }
}
