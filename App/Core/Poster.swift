import SwiftUI

// Poster look for the main screens, copied from the onboarding pages (OnboardingView stays as it is).

/// One type scale for poster screens.
enum PosterType {
    /// The big name on a full-bleed poster.
    static func display(_ design: Font.Design) -> Font { .system(size: 50, weight: .bold, design: design) }
    /// Screen title, like "Themes".
    static func title(_ design: Font.Design) -> Font { .system(size: 34, weight: .bold, design: design) }
    /// Title on a poster card.
    static func card(_ design: Font.Design) -> Font { .system(size: 26, weight: .bold, design: design) }
    /// The one line under a big name.
    static let lede: Font = .system(size: 17, weight: .medium)
}

/// Onboarding's page dots: a long pill for the page you're on.
struct PageDots: View {
    let count: Int
    let index: Int
    var color: Color = .white
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(color.opacity(i == index ? 1 : 0.35))
                    .frame(width: i == index ? 22 : 8, height: 8)
            }
        }
        .animation(.snappy, value: index)
        .accessibilityHidden(true)
    }
}

extension AnyTransition {
    /// Onboarding's page change: in from the right, out by fading.
    static var posterPage: AnyTransition {
        .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity)
    }
}

extension View {
    /// Slow zoom in and out, so a still photo feels alive. Off with Reduce Motion and in screenshots.
    func breathing(_ on: Bool) -> some View {
        let phases: [Bool] = on ? [false, true] : [false]
        return phaseAnimator(phases) { content, up in
            content.scaleEffect(up ? 1.07 : 1)
        } animation: { _ in
            Animation.easeInOut(duration: 14)
        }
    }
}
