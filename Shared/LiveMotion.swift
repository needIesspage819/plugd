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
        switch period {
        case .seconds(let t): _clockHandRotationEffect(.custom(t), in: .current, anchor: anchor)
        case .secondHand: _clockHandRotationEffect(.secondHand, in: .current, anchor: anchor)
        case .minuteHand: _clockHandRotationEffect(.minuteHand, in: .current, anchor: anchor)
        case .hourHand: _clockHandRotationEffect(.hourHand, in: .current, anchor: anchor)
        }
    }
}

/// A view that keeps turning, like a record or a fan.
struct LiveSpin<Content: View>: View {
    var period: TimeInterval
    @ViewBuilder var content: Content
    var body: some View { content.liveRotation(.seconds(period)) }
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
            ZStack {
                ForEach(Array(lanes.enumerated()), id: \.offset) { li, lane in
                    ring(li, lane: lane, along: along, across: across, W: W, H: H)
                }
            }
            .frame(width: W, height: H)
            .clipped()
        }
    }

    /// One wheel. Its rim passes through the window along the lane; `copies` sprites sit evenly round the rim,
    /// so about `perLane` of them are in view at once.
    private func ring(_ li: Int, lane: Double, along: CGFloat, across: CGFloat, W: CGFloat, H: CGFloat) -> some View {
        let R = along * 3.2                                         // big wheel: the visible arc is almost straight
        let visibleAngle = Double(along / R)                         // radians of rim inside the window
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
                let a = base + 2 * .pi * Double(k) / Double(copies) + Double((li * 7 + seed) % 5) * 0.05
                let r = Double(((k * 37 + li * 11 + seed * 5) % 100)) / 100
                let s = short * (size.lowerBound + (size.upperBound - size.lowerBound) * r)
                let img = sprites.isEmpty ? nil : sprites[(k + li + seed) % sprites.count]
                let wobble = (Double((k * 13 + li) % 9) - 4) / 4 * Double(across) * 0.05  // lanes are not ruler-straight
                if let img {
                    Image(uiImage: img).resizable().scaledToFit()
                        .frame(width: s, height: s)
                        .scaleEffect(x: faceAlong && direction == .left ? -1 : 1, y: 1)
                        // keep the sprite level where it crosses the window
                        .rotationEffect(.radians(a - base))
                        .position(x: R + (R + wobble) * sin(a), y: R - (R + wobble) * cos(a))
                }
            }
        }
        .frame(width: D, height: D)
        .liveRotation(.seconds(period))
        .position(x: centre.x, y: centre.y)
        .opacity(opacity)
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
