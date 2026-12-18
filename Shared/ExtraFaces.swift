import SwiftUI
import WidgetKit

/// Analog clock on the theme's real photo (widget + in-app preview).
struct ClockFace: View {
    let theme: PlugdTheme
    let date: Date
    /// Set by the in-app widget wall; a real widget leaves it nil and reads its family from the system.
    var size: WidgetFamily? = nil
    @Environment(\.widgetFamily) private var envFamily
    private var family: WidgetFamily { size ?? envFamily }

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            HStack(spacing: s * 0.1) {
                dial(side: s * 0.86)
                if family == .systemMedium {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(date, format: .dateTime.weekday(.wide))
                            .font(.system(size: s * 0.11, weight: .semibold, design: theme.fontDesign))
                            .foregroundStyle(theme.accent)
                        Text(date, format: .dateTime.month(.abbreviated).day())
                            .font(.system(size: s * 0.2, weight: .bold, design: theme.fontDesign))
                            .foregroundStyle(.white)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .shadow(color: .black.opacity(0.5), radius: 4)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, family == .systemMedium ? s * 0.12 : 0)
            .frame(width: g.size.width, height: g.size.height)
        }
    }

    private func dial(side: CGFloat) -> some View {
        return ZStack {
            Group {
                if let img = theme.widgetPhoto(0) { Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill() }
                else { ThemeArt(theme: theme, variant: 2) }
            }
            .frame(width: side, height: side)
            .overlay(RadialGradient(colors: [.clear, .black.opacity(0.55)], center: .center, startRadius: side * 0.1, endRadius: side * 0.55))
            .clipShape(Circle())
            Circle().strokeBorder(
                AngularGradient(colors: [.white.opacity(0.9), theme.accent, .white.opacity(0.4), theme.accent, .white.opacity(0.9)], center: .center),
                lineWidth: side * 0.035)
            ForEach(0..<12, id: \.self) { i in
                Capsule().fill(.white.opacity(i % 3 == 0 ? 0.95 : 0.6))
                    .frame(width: side * (i % 3 == 0 ? 0.03 : 0.018), height: side * (i % 3 == 0 ? 0.09 : 0.05))
                    .offset(y: -side * 0.38)
                    .rotationEffect(.degrees(Double(i) * 30))
            }
            // Live hands: the system turns them every frame, so the clock is always right and the second hand sweeps.
            #if LIVE_CLOCK
            hand(length: side * 0.25, width: side * 0.05, color: .white).liveRotation(.hourHand)
            hand(length: side * 0.36, width: side * 0.03, color: .white).liveRotation(.minuteHand)
            ZStack {
                Capsule().fill(theme.accent).frame(width: side * 0.012, height: side * 0.46).offset(y: -side * 0.13)
                Circle().fill(theme.accent).frame(width: side * 0.035).offset(y: -side * 0.3)
            }
            .shadow(color: .black.opacity(0.45), radius: 1.5, y: 1)
            .liveRotation(.secondHand)
            #else
            TickHand(kind: .hour, size: side, date: date).shadow(color: .black.opacity(0.5), radius: 2, y: 1)
            TickHand(kind: .minute, size: side, date: date).shadow(color: .black.opacity(0.5), radius: 2, y: 1)
            TickHand(kind: .second, size: side, color: theme.accent, date: date).shadow(color: .black.opacity(0.45), radius: 1.5, y: 1)
            #endif
            Circle().fill(theme.accent).frame(width: side * 0.09)
                .overlay(Circle().fill(.white).frame(width: side * 0.03))
        }
        .frame(width: side, height: side)
        .shadow(color: .black.opacity(0.5), radius: side * 0.04, y: side * 0.02)
    }

    private func hand(length: CGFloat, width: CGFloat, color: Color) -> some View {
        Capsule().fill(color)
            .frame(width: width, height: length)
            .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
            .offset(y: -length / 2)
    }
}

/// Big day count on the theme photo, with the theme's real object when there's room.
struct CountdownBig: View {
    let theme: PlugdTheme
    let days: Int
    let label: String
    var object = false
    /// The day before, the big number turns into a live hours:minutes:seconds countdown to this moment.
    var target: Date? = nil
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack(alignment: .bottomLeading) {
                if object, let obj = Cutouts.trimmed(theme, 1) {
                    Image(uiImage: obj).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit()
                        .frame(maxWidth: g.size.width * 0.42, maxHeight: g.size.height * 0.86)
                        .shadow(color: .black.opacity(0.5), radius: 8, y: 5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                        .padding(.trailing, s * 0.06)
                }
                // The label rides above the big number, never as a small line under it.
                VStack(alignment: .leading, spacing: 0) {
                    Text(label)
                        .font(.system(size: s * 0.09, weight: .semibold, design: theme.fontDesign))
                        .foregroundStyle(theme.accent)
                        .lineLimit(2).minimumScaleFactor(0.7)
                    if days == 1, let target {
                        // Live: the system counts this down every second, no timeline reloads.
                        Text(target, style: .timer)
                            .font(.system(size: s * 0.17, weight: .heavy, design: theme.fontDesign))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    } else {
                        Text(days == 0 ? "Today" : "\(days)")
                            .font(.system(size: s * 0.44, weight: .heavy, design: theme.fontDesign))
                            .foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.5)
                    }
                }
                .shadow(color: .black.opacity(0.6), radius: 5)
                // With the object on the right, the words stay on the left half so "Today" can't run under it.
                .frame(maxWidth: object ? g.size.width * 0.52 : .infinity, alignment: .leading)
                .padding(s * 0.1)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// Instant-photo pile (Photo pile widget + in-app preview).
struct PhotoStackFace: View {
    let theme: PlugdTheme
    let date: Date
    /// Taps on the widget; each one deals the next photo onto the pile.
    var taps = 0
    var size: WidgetFamily? = nil
    @Environment(\.widgetFamily) private var envFamily
    private var family: WidgetFamily { size ?? envFamily }
    private var step: Int { let c = Calendar.current; return c.component(.hour, from: date) * 4 + c.component(.minute, from: date) / 15 + taps }

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let n = family == .systemSmall ? 2 : 3
            let tilts: [Double] = [-11, 8, -3]
            let offs: [CGSize] = family == .systemSmall
                ? [CGSize(width: -s * 0.06, height: s * 0.03), CGSize(width: s * 0.05, height: -s * 0.02)]
                : [CGSize(width: -s * 0.55, height: s * 0.04), CGSize(width: s * 0.55, height: s * 0.02), .zero]
            // Large: smaller prints pulled in, so the tilted outer ones stay inside the widget.
            let side = family == .systemSmall ? s * 0.7 : family == .systemLarge ? s * 0.52 : s * 0.66
            ZStack {
                ForEach(0..<n, id: \.self) { i in
                    Polaroid(image: theme.widgetPhoto(step + i), side: side, caption: i == n - 1 ? theme.name.lowercased() : nil, ink: theme.accent)
                        .rotationEffect(.degrees(tilts[i % 3] + Double((step * 7 + i * 3) % 5) - 2))
                        .offset(family == .systemLarge && i < 2 ? CGSize(width: offs[i].width * 0.3, height: (i == 0 ? -1 : 1) * s * 0.17) : offs[i])
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

private struct Polaroid: View {
    let image: UIImage?
    let side: CGFloat
    let caption: String?
    let ink: Color
    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let image { Image(uiImage: image).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill() } else { ink.opacity(0.4) }
            }
            .frame(width: side * 0.86, height: side * 0.86)
            .clipped()
            .padding(.top, side * 0.07)
            Text(caption ?? " ")
                .font(.system(size: side * 0.09, weight: .medium, design: .serif).italic())
                .foregroundStyle(Color(white: 0.2))
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(height: side * 0.17)
        }
        .frame(width: side)
        .background(Color(red: 0.98, green: 0.97, blue: 0.95))
        .overlay(alignment: .top) {
            Rectangle().fill(Color(red: 0.94, green: 0.9, blue: 0.8).opacity(0.75))
                .frame(width: side * 0.34, height: side * 0.09)
                .rotationEffect(.degrees(-4)).offset(y: -side * 0.04)
        }
        .shadow(color: .black.opacity(0.45), radius: side * 0.05, y: side * 0.03)
    }
}

