import SwiftUI
import UIKit

/// Full-screen charging animation. Opens by itself when the phone is plugged in
/// (with the Shortcuts automation) and closes on tap.
struct ChargingScreenView: View {
    @EnvironmentObject var battery: BatteryMonitor
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Glow().ignoresSafeArea()
            VStack(spacing: 32) {
                Spacer()
                LiquidRing(level: battery.level, charging: battery.isCharging)
                    .frame(width: 280, height: 280)
                VStack(spacing: 8) {
                    Text(subtitle)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                    if battery.isCharging && !battery.isFull {
                        Text("\(ChargeMath.speed(rate: battery.rate).rawValue) charging")
                            .font(.subheadline)
                            .foregroundStyle(PlugdTheme.glow)
                    }
                }
                Spacer()
                Text("Tap to close")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.4))
                    .padding(.bottom, 24)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { dismiss() }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = battery.isCharging
            if battery.isCharging { LiveActivityManager.startOrUpdate(battery.state) }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var subtitle: String {
        if !battery.hasReading { return "Battery info not available" }
        if battery.isFull { return "Fully charged" }
        if !battery.isCharging { return "Plug in to charge" }
        if let minutes = battery.minutesToFull {
            return "Full in about \(ChargeMath.timeText(minutes: minutes))"
        }
        return "Charging"
    }
}

/// Animated ring with a liquid fill at the battery level.
struct LiquidRing: View {
    var level: Double
    var charging: Bool

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                Circle().fill(Color.white.opacity(0.06))
                Wave(level: level, phase: charging ? t * 2.2 : 0, amplitude: charging ? 0.035 : 0.01)
                    .fill(PlugdTheme.fill)
                    .clipShape(Circle())
                Wave(level: level, phase: charging ? -t * 1.6 + 1 : 0, amplitude: charging ? 0.025 : 0.008)
                    .fill(PlugdTheme.cool.opacity(0.35))
                    .clipShape(Circle())
                Circle()
                    .stroke(AngularGradient(colors: [PlugdTheme.hot, PlugdTheme.glow, PlugdTheme.cool, PlugdTheme.hot],
                                            center: .center,
                                            angle: .radians(charging ? t : 0)),
                            lineWidth: 6)
                    .shadow(color: PlugdTheme.glow.opacity(charging ? 0.8 : 0.2), radius: 18)
                VStack(spacing: 0) {
                    Text("\(Int((level * 100).rounded()))%")
                        .font(.system(size: 64, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .shadow(radius: 6)
                    if charging {
                        Image(systemName: "bolt.fill")
                            .font(.title2)
                            .foregroundStyle(.white)
                            .opacity(0.6 + 0.4 * sin(t * 3))
                    }
                }
            }
        }
    }
}

struct Wave: Shape {
    var level: Double
    var phase: Double
    var amplitude: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let waterY = rect.height * (1 - min(max(level, 0), 1))
        let amp = rect.height * amplitude
        path.move(to: CGPoint(x: 0, y: rect.height))
        stride(from: 0.0, through: Double(rect.width), by: 2).forEach { x in
            let relative = x / Double(rect.width)
            let y = Double(waterY) + sin(relative * 2 * .pi * 1.5 + phase) * Double(amp)
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

/// Soft moving glow behind the charging screen.
struct Glow: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                ZStack {
                    Circle().fill(PlugdTheme.hot.opacity(0.35))
                        .frame(width: geo.size.width * 1.1)
                        .offset(x: cos(t * 0.4) * 80, y: -geo.size.height * 0.25 + sin(t * 0.5) * 60)
                    Circle().fill(PlugdTheme.cool.opacity(0.35))
                        .frame(width: geo.size.width * 1.0)
                        .offset(x: sin(t * 0.3) * 90, y: geo.size.height * 0.25 + cos(t * 0.45) * 60)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .blur(radius: 80)
            }
        }
    }
}
