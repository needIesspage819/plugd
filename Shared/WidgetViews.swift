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
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: charging ? "bolt.fill" : "battery.100")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.accent)
                Spacer()
                Text(charging ? "Charging" : "Battery")
                    .font(.system(size: 11, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(theme.inkSoft)
            }
            Spacer(minLength: 0)
            ZStack {
                BatteryRing(theme: theme, level: level ?? 0, lineWidth: 9)
                Text(level.map { "\(Int(($0 * 100).rounded()))" } ?? "--")
                    .font(.system(size: 30, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .frame(width: 84, height: 84)
            .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
            Text(fullText ?? (level == nil ? "Open Plugd once" : "Plugd"))
                .font(.system(size: 11, weight: .medium, design: theme.fontDesign))
                .foregroundStyle(theme.inkSoft)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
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
                Text(level.map { "\(Int(($0 * 100).rounded()))%" } ?? "--")
                    .font(.system(size: 44, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.ink)
                    .monospacedDigit()
                Text(charging ? (fullText ?? "Charging") : "On battery")
                    .font(.system(size: 14, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(theme.inkSoft)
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
        VStack(alignment: .leading, spacing: 2) {
            Text(date.formatted(.dateTime.weekday(.wide)).uppercased())
                .font(.system(size: 12, weight: .bold, design: theme.fontDesign))
                .foregroundStyle(theme.accent)
                .tracking(1.2)
            Text(date.formatted(.dateTime.day()))
                .font(.system(size: 64, weight: .bold, design: theme.fontDesign))
                .foregroundStyle(theme.ink)
                .minimumScaleFactor(0.5)
            Spacer(minLength: 0)
            Text(date.formatted(.dateTime.month(.wide).year()))
                .font(.system(size: 13, weight: .medium, design: theme.fontDesign))
                .foregroundStyle(theme.inkSoft)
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
            Text(theme.name)
                .font(.system(size: 12, weight: .semibold, design: theme.fontDesign))
                .opacity(0.85)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Lock Screen Live Activity face. Moves on its own while Plugd is closed.
struct ChargeLockFace: View {
    let theme: PlugdTheme
    let state: ChargeAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("Plugd", systemImage: "bolt.fill")
                    .font(.system(size: 13, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.accent)
                Spacer()
                Text(state.speed + " charge")
                    .font(.system(size: 12, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(.white.opacity(0.7))
            }
            HStack(alignment: .lastTextBaseline) {
                Text("\(Int((state.level * 100).rounded()))%")
                    .font(.system(size: 40, weight: .bold, design: theme.fontDesign))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                Text("at \(state.updatedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 12, design: theme.fontDesign))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("Full in")
                        .font(.system(size: 12, design: theme.fontDesign))
                        .foregroundStyle(.white.opacity(0.6))
                    Text(timerInterval: state.updatedAt...max(state.fullAt, state.updatedAt.addingTimeInterval(1)), countsDown: true)
                        .font(.system(size: 22, weight: .bold, design: theme.fontDesign))
                        .monospacedDigit()
                        .foregroundStyle(theme.accent)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110, alignment: .trailing)
                }
            }
            ProgressView(timerInterval: state.fillStart...max(state.fullAt, state.fillStart.addingTimeInterval(1)), countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .tint(theme.accent)
        }
        .padding(16)
    }
}
