import SwiftUI

/// A clock hand for widget faces on builds without the live clock effect.
///
/// The timer-font trick (Text(.timer) with hand fonts) does not work: iOS draws timer text in its own digits,
/// so faces showed big numbers. This draws a plain hand at the time the widget was drawn instead.
/// Sizes match the LIVE_CLOCK hands (fractions of `size`).
struct TickHand: View {
    enum Kind: String { case hour = "PlugdHour", minute = "PlugdMinute", second = "PlugdSecond" }
    let kind: Kind
    let size: CGFloat
    var color: Color = .white
    var date: Date = Date()

    var body: some View {
        ZStack {
            switch kind {
            case .hour:
                Capsule().fill(color).frame(width: size * 0.045, height: size * 0.25).offset(y: -size * 0.1)
            case .minute:
                Capsule().fill(color).frame(width: size * 0.03, height: size * 0.36).offset(y: -size * 0.15)
            case .second:
                // A frozen second hand looks broken, so it only shows where the clock effect works.
                Color.clear
            }
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(angle))
        .accessibilityHidden(true)
    }

    private var angle: Double {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let h = Double(c.hour ?? 0), m = Double(c.minute ?? 0), s = Double(c.second ?? 0)
        switch kind {
        case .hour: return (h.truncatingRemainder(dividingBy: 12) + m / 60) * 30
        case .minute: return (m + s / 60) * 6
        case .second: return s * 6
        }
    }

    /// Midnight the day before (kept for the clocks test screen).
    static var reference: Date {
        let cal = Calendar.current
        let midnight = cal.startOfDay(for: Date())
        return cal.date(byAdding: .day, value: -1, to: midnight) ?? midnight.addingTimeInterval(-86_400)
    }
}
