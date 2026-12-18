import SwiftUI
import WidgetKit

// Widget faces. They live in Shared so the app can show the same faces as previews.

struct BatteryRing: View {
    let theme: PlugdTheme
    let level: Double
    var lineWidth: CGFloat = 10
    var body: some View {
        ZStack {
            Circle().stroke(theme.ink.opacity(0.12), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.02, min(level, 1)))
                .stroke(AngularGradient(colors: [theme.c2, theme.accent, theme.c2], center: .center),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: theme.accent.opacity(theme.isDark ? 0.6 : 0.2), radius: lineWidth * 0.6)
        }
    }
}

struct BatterySmallFace: View {
    let theme: PlugdTheme
    let level: Double?
    let charging: Bool
    var fullText: String? = nil

    var body: some View {
        // Status sits in the top row, so nothing small hangs under the big number.
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: charging ? "bolt.fill" : "battery.100")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.accent)
                Spacer(minLength: 0)
                Text(level == nil ? "Open Plugd" : (fullText ?? (charging ? "Charging" : "Battery")))
                    .font(.system(size: 11, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(theme.inkSoft)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 4)
            ZStack {
                BatteryRing(theme: theme, level: level ?? 0, lineWidth: 10)
                Text(level.map { "\(Int(($0 * 100).rounded()))" } ?? "--")
                    .font(.system(size: 34, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .frame(width: 96, height: 96)
            .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
    }
}

struct BatteryMediumFace: View {
    let theme: PlugdTheme
    let level: Double?
    let charging: Bool
    var fullText: String? = nil

    var body: some View {
        HStack(spacing: 18) {
            ZStack {
                BatteryRing(theme: theme, level: level ?? 0, lineWidth: 11)
                Image(systemName: charging ? "bolt.fill" : "iphone")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(theme.accent)
            }
            .frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 6) {
                Text(charging ? (fullText ?? "Charging") : "On battery")
                    .font(.system(size: 14, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(theme.accent)
                    .lineLimit(1)
                Text(level.map { "\(Int(($0 * 100).rounded()))%" } ?? "--")
                    .font(.system(size: 44, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.ink)
                    .monospacedDigit()
                Capsule()
                    .fill(theme.ink.opacity(0.12))
                    .frame(height: 8)
                    .overlay(alignment: .leading) {
                        GeometryReader { g in
                            Capsule().fill(theme.fill).frame(width: g.size.width * CGFloat(level ?? 0))
                        }
                    }
            }
        }
    }
}

struct DateFace: View {
    let theme: PlugdTheme
    let date: Date
    var body: some View {
        // Weekday and month ride above the big day; nothing small under it.
        VStack(alignment: .leading, spacing: 0) {
            Text("\(date.formatted(.dateTime.weekday(.wide))) · \(date.formatted(.dateTime.month(.abbreviated)))".uppercased())
                .font(.system(size: 12, weight: .bold, design: theme.fontDesign))
                .foregroundStyle(theme.accent)
                .tracking(1.2)
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Text(date.formatted(.dateTime.day()))
                .font(.system(size: 80, weight: .bold, design: theme.fontDesign))
                .foregroundStyle(theme.ink)
                .lineLimit(1).minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct ArtFace: View {
    let theme: PlugdTheme
    let date: Date
    var size: WidgetFamily? = nil
    @Environment(\.widgetFamily) private var envFamily
    private var points: CGFloat {
        switch size ?? envFamily {
        case .systemLarge: return 56
        case .systemMedium: return 40
        default: return 30
        }
    }
    var body: some View {
        VStack(alignment: .leading) {
            Spacer()
            Text(date, style: .time)
                .font(.system(size: points, weight: .bold, design: theme.fontDesign))
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .foregroundStyle(.white)
        .photoLegible()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Lock Screen analog clock: the system tints it, so it is plain shapes on the frosted round.
struct LockClockFace: View {
    let date: Date
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                AccessoryWidgetBackground()
                ForEach(0..<12, id: \.self) { i in
                    Capsule()
                        .fill(.white.opacity(i % 3 == 0 ? 1 : 0.55))
                        .frame(width: s * (i % 3 == 0 ? 0.045 : 0.028), height: s * (i % 3 == 0 ? 0.11 : 0.06))
                        .offset(y: -s * 0.39)
                        .rotationEffect(.degrees(Double(i) * 30))
                }
                TickHand(kind: .hour, size: s * 1.05, date: date)
                TickHand(kind: .minute, size: s * 1.05, date: date)
                Circle().fill(.white).frame(width: s * 0.09)
            }
            .frame(width: s, height: s)
            .position(x: g.size.width / 2, y: g.size.height / 2)
        }
        .widgetAccentable()
    }
}

/// Small: one object. Medium: both of the theme's objects side by side, like stickers on the screen.
/// Large: the two objects scattered, the second one smaller and tilted.
struct StickerSpread: View {
    let theme: PlugdTheme
    let pop: Bool
    /// Set by the in-app widget wall; a real widget leaves it nil and reads its family from the system.
    var size: WidgetFamily? = nil
    @Environment(\.widgetFamily) private var envFamily
    private var family: WidgetFamily { size ?? envFamily }
    var body: some View {
        let first = pop ? 3 : 1, second = pop ? 1 : 3
        if family == .systemSmall || Cutouts.image(theme, 3) == nil {
            StickerFace(theme: theme, variant: first)
        } else if family == .systemMedium {
            HStack(spacing: 0) {
                StickerFace(theme: theme, variant: first)
                StickerFace(theme: theme, variant: second).rotationEffect(.degrees(6)).scaleEffect(0.9)
            }
        } else {
            ZStack {
                StickerFace(theme: theme, variant: first).scaleEffect(0.78).offset(x: -40, y: -36)
                StickerFace(theme: theme, variant: second).scaleEffect(0.55).rotationEffect(.degrees(-8)).offset(x: 78, y: 96)
            }
        }
    }
}

/// Battery on the Lock Screen (circular gauge, rectangular, inline). The system tints it.
struct BatteryLockFace: View {
    let level: Double?
    let charging: Bool
    let family: WidgetFamily
    private var pct: Int { Int(((level ?? 0) * 100).rounded()) }
    private var symbol: String { charging ? "bolt.fill" : "battery.100" }
    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: level ?? 0) {
                Image(systemName: symbol)
            } currentValueLabel: {
                Text("\(pct)")
            }
            .gaugeStyle(.accessoryCircular)
        case .accessoryInline:
            Label("\(pct)%", systemImage: symbol)
        default:
            VStack(alignment: .leading, spacing: 2) {
                Label(charging ? "Charging" : "Battery", systemImage: symbol)
                    .font(.caption.weight(.semibold))
                Text("\(pct)%").font(.title2.weight(.bold)).monospacedDigit()
                ProgressView(value: level ?? 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Countdown on the Lock Screen (rectangular or inline). The day before, it counts the hours live.
struct CountdownLockFace: View {
    let title: String
    let days: Int
    let target: Date
    var inline = false

    static func label(_ days: Int, _ title: String) -> String {
        days == 0 ? title : days == 1 ? "\(title) in" : "days until \(title)"
    }

    var body: some View {
        if inline {
            Text(days == 0 ? "\(title) today" : days == 1 ? "\(title) tomorrow" : "\(days) days to \(title)")
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text(Self.label(days, title)).font(.caption.weight(.semibold)).lineLimit(1)
                if days == 1 {
                    Text(target, style: .timer).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                } else {
                    Text(days == 0 ? "Today" : "\(days)").font(.system(size: 30, weight: .bold, design: .rounded))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Text over photos

/// Legible words on busy photos: the theme accent lifted toward white until it reads on a darkened
/// picture (hue kept), plus a crisp + soft shadow and a blurred shadow pool instead of a hard box.
enum PhotoInk {
    static func rgb(_ hex: String) -> (Double, Double, Double) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        return (Double((v >> 16) & 0xFF) / 255, Double((v >> 8) & 0xFF) / 255, Double(v & 0xFF) / 255)
    }

    /// WCAG relative luminance, 0 (black) ... 1 (white).
    static func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
        func lin(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
    }

    /// Mix with white in 5% steps until the colour reaches `target` luminance.
    /// 0.36 on a photo darkened to ~0.06 by the shadow pool is about 4:1 and keeps reds red, not pastel.
    static func lifted(_ hex: String, target: Double = 0.36) -> Color {
        let (r, g, b) = rgb(hex)
        var k = 0.0
        while k < 1 && luminance(r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k) < target { k += 0.05 }
        k = min(k, 1)
        return Color(.sRGB, red: r + (1 - r) * k, green: g + (1 - g) * k, blue: b + (1 - b) * k, opacity: 1)
    }
}

extension PlugdTheme {
    /// Accent for captions laid straight on a photo.
    var photoAccent: Color { PhotoInk.lifted(accentHex) }
}

struct PhotoLegible: ViewModifier {
    var pool = true
    @Environment(\.widgetRenderingMode) private var mode
    func body(content: Content) -> some View {
        content
            .shadow(color: .black.opacity(0.55), radius: 1, y: 1)
            .shadow(color: .black.opacity(0.35), radius: 6)
            .background {
                // Tinted/clear modes turn black into the tint, so the pool only draws in full colour.
                if pool && mode == .fullColor {
                    Ellipse().fill(Color.black.opacity(0.34)).blur(radius: 16).padding(-10)
                }
            }
    }
}

extension View {
    /// Use on any text that sits directly on a photo.
    func photoLegible(pool: Bool = true) -> some View { modifier(PhotoLegible(pool: pool)) }
}
