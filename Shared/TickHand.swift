import SwiftUI

/// A clock hand that keeps time live inside a widget without the old clock-hand effect.
///
/// `Text(ref, style: .timer)` counts up every second by itself, even in a widget. With `ref` at midnight the
/// day before it reads "HH:MM:SS". The Plugd hand fonts (Resources/Fonts, made by tools/fonts) draw every
/// digit as nothing and swap the right digits for a picture of the hand at the right angle, so the hand
/// ticks once a second (hour hand every 10 minutes). The font's square is the hand's square, centre in the middle.
struct TickHand: View {
    enum Kind: String { case hour = "PlugdHour", minute = "PlugdMinute", second = "PlugdSecond" }
    let kind: Kind
    let size: CGFloat
    var color: Color = .white

    var body: some View {
        Text(Self.reference, style: .timer)
            .font(.custom(kind.rawValue, fixedSize: size))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .fixedSize()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    /// Midnight the day before, so the timer always shows two hour digits (24 to 47).
    static var reference: Date {
        let cal = Calendar.current
        let midnight = cal.startOfDay(for: Date())
        return cal.date(byAdding: .day, value: -1, to: midnight) ?? midnight.addingTimeInterval(-86_400)
    }
}
