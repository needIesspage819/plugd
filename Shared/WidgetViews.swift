import SwiftUI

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
    var body: some View {
        VStack(alignment: .leading) {
            Spacer()
            Text(date, style: .time)
                .font(.system(size: 30, weight: .bold, design: theme.fontDesign))
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

