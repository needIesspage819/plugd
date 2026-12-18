import SwiftUI
import UIKit

// MARK: - Haptics

@MainActor
enum Haptics {
    static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard AppState.shared.haptics else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
    static func success() {
        guard AppState.shared.haptics else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func select() {
        guard AppState.shared.haptics else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }
}

// MARK: - Screen background

/// Dark or light base with a soft glow of the theme's art at the top.
struct ScreenBackground: View {
    let theme: PlugdTheme
    var body: some View {
        ZStack(alignment: .top) {
            theme.c0
            ThemeArt(theme: theme, style: .aurora, variant: 3)
                .frame(height: 420)
                .blur(radius: 50)
                .opacity(theme.isDark ? 0.42 : 0.5)
                .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
        }
        .ignoresSafeArea()
    }
}

// MARK: - Cards

struct CardModifier: ViewModifier {
    let theme: PlugdTheme
    var padding: CGFloat = 16
    var radius: CGFloat = 24
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(theme.isDark ? Color.white.opacity(0.065) : Color.white.opacity(0.72))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(theme.isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.06), lineWidth: 1)
            )
    }
}

extension View {
    func card(_ theme: PlugdTheme, padding: CGFloat = 16, radius: CGFloat = 24) -> some View {
        modifier(CardModifier(theme: theme, padding: padding, radius: radius))
    }
}

// MARK: - Text

struct ScreenTitle: View {
    let theme: PlugdTheme
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 34, weight: .bold, design: theme.fontDesign))
                .foregroundStyle(theme.ink)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 15, weight: .medium, design: theme.fontDesign))
                    .foregroundStyle(theme.inkSoft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SectionHeader: View {
    let theme: PlugdTheme
    let title: String
    var action: String? = nil
    var onAction: (() -> Void)? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 24, weight: .bold, design: theme.fontDesign))
                .foregroundStyle(theme.ink)
            Spacer()
            if let action, let onAction {
                Button { Haptics.tap(); onAction() } label: { Text(action).hitTarget() }
                    .font(.system(size: 15, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(theme.accent)
                    .padding(.vertical, -8) // keep the row height; the tap area stays 44pt
                    .accessibilityLabel("See all \(title)")
            }
        }
    }
}

// MARK: - Buttons

extension PlugdTheme {
    /// Text color on top of the accent color.
    var onAccent: Color { accent.luminance > 0.55 ? Color(hex: "101010") : .white }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let theme: PlugdTheme
    var wide = true
    /// Taller, bolder: the one main action on a screen.
    var big = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: big ? 19 : 17, weight: big ? .bold : .semibold, design: theme.fontDesign))
            .foregroundStyle(theme.onAccent)
            .frame(maxWidth: wide ? .infinity : nil)
            .padding(.vertical, big ? 19 : 15)
            .padding(.horizontal, 22)
            .background(Capsule().fill(theme.accent))
            .shadow(color: theme.accent.opacity(theme.isDark ? 0.45 : 0.25), radius: 16, y: 6)
            .pressed(configuration.isPressed, scale: 0.97, reduceMotion: reduceMotion)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let theme: PlugdTheme
    var wide = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold, design: theme.fontDesign))
            .foregroundStyle(theme.ink)
            .frame(maxWidth: wide ? .infinity : nil)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .background(Capsule().fill(theme.ink.opacity(0.08)))
            .overlay(Capsule().strokeBorder(theme.ink.opacity(0.12), lineWidth: 1))
            .pressed(configuration.isPressed, scale: 0.97, reduceMotion: reduceMotion)
    }
}

/// Bouncy press for tiles and cards. The one shared press look for every tappable card.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pressed(configuration.isPressed, scale: 0.96, reduceMotion: reduceMotion)
    }
}

extension View {
    /// Press feedback: a springy shrink, or a plain dim when Reduce Motion is on.
    func pressed(_ isPressed: Bool, scale: CGFloat, reduceMotion: Bool) -> some View {
        let s: CGFloat = (isPressed && !reduceMotion) ? scale : 1
        let o: Double = (isPressed && reduceMotion) ? 0.7 : 1
        let anim: Animation = reduceMotion ? Animation.easeOut(duration: 0.12) : Animation.spring(duration: 0.22, bounce: 0.35)
        return self
            .scaleEffect(s)
            .opacity(o)
            .animation(anim, value: isPressed)
    }

    /// Grows the tap area to Apple's 44pt minimum without changing how it looks.
    func hitTarget() -> some View {
        frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
}

extension Animation {
    /// A spring for selection changes; nil (no motion) when Reduce Motion is on.
    static func select(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : Animation.spring(duration: 0.3, bounce: 0.25)
    }
}

/// Round frosted button for icons that sit on top of art.
struct GlassIcon: View {
    let symbol: String
    var size: CGFloat = 44
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.38, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(.ultraThinMaterial))
            .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
            .environment(\.colorScheme, .dark)
    }
}

/// Small spaced caps label above a big title, like "NOW USING".
struct Kicker: View {
    let text: String
    var color: Color = .white.opacity(0.72)
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .heavy))
            .tracking(1.6)
            .foregroundStyle(color)
    }
}

// MARK: - Chips

struct Chip: View {
    let theme: PlugdTheme
    let label: String
    var symbol: String? = nil
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button {
            Haptics.select(); action()
        } label: {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).font(.system(size: 12, weight: .bold)) }
                Text(label)
            }
            .font(.system(size: 14, weight: .semibold, design: theme.fontDesign))
            .foregroundStyle(selected ? theme.onAccent : theme.ink.opacity(0.85))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(selected ? theme.accent : theme.ink.opacity(0.08)))
            .hitTarget()
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Toast

struct ToastView: View {
    let theme: PlugdTheme
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.accent)
            Text(text).font(.system(size: 15, weight: .semibold, design: theme.fontDesign))
        }
        .foregroundStyle(theme.ink)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(theme.ink.opacity(0.1), lineWidth: 1))
        .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
    }
}

// MARK: - Small pieces

struct IconBadge: View {
    let theme: PlugdTheme
    let symbol: String
    var tint: Color? = nil
    var size: CGFloat = 38
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(tint ?? theme.accent)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).fill((tint ?? theme.accent).opacity(0.16)))
    }
}

struct Swatches: View {
    let theme: PlugdTheme
    var size: CGFloat = 16
    var body: some View {
        HStack(spacing: -size * 0.3) {
            ForEach(Array((theme.palette + [theme.accentHex]).enumerated()), id: \.offset) { _, hex in
                Circle().fill(Color(hex: hex))
                    .frame(width: size, height: size)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            }
        }
    }
}
