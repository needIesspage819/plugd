import SwiftUI

// Live Activity faces. In Shared so the app can show them as previews.

/// What the Live Activity should say right now.
enum ChargePhase {
    case charging, full, unplugged
    /// Plugd slept past its own "full" guess, so the % on screen is old.
    case likelyFull
}

extension ChargeAttributes.ContentState {
    var percent: Int { ChargeMath.displayPercent(level) }
    /// For Text(timerInterval:): counts down to full on its own while Plugd is closed.
    var countdown: ClosedRange<Date> { updatedAt...max(fullAt, updatedAt.addingTimeInterval(1)) }
    /// For ProgressView(timerInterval:): starts at `level` now and fills by `fullAt`.
    var fill: ClosedRange<Date> { fillStart...max(fullAt, fillStart.addingTimeInterval(1)) }

    func phase(stale: Bool) -> ChargePhase {
        if !isCharging { return .unplugged }
        if level >= 0.995 { return .full }
        return stale ? .likelyFull : .charging
    }
}

/// The level bar: a live timer bar while charging, a still bar otherwise.
struct ChargeLiveBar: View {
    let theme: PlugdTheme
    let state: ChargeAttributes.ContentState
    let phase: ChargePhase
    var height: CGFloat = 8

    var body: some View {
        Group {
            if phase == .charging {
                ProgressView(timerInterval: state.fill, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
            } else {
                ProgressView(value: phase == .unplugged ? state.level : 1)
            }
        }
        .progressViewStyle(.linear)
        .tint(LinearGradient(colors: [theme.c2, theme.accent], startPoint: .leading, endPoint: .trailing))
        .scaleEffect(x: 1, y: height / 4, anchor: .center)
        .frame(height: height)
        .shadow(color: theme.accent.opacity(phase == .unplugged ? 0 : 0.7), radius: 6)
    }
}

/// Right-hand status: live countdown, or a plain word when not charging.
struct ChargeLiveStatus: View {
    let theme: PlugdTheme
    let state: ChargeAttributes.ContentState
    let phase: ChargePhase
    var size: CGFloat = 26

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(label)
                .font(.system(size: size * 0.44, weight: .semibold, design: theme.fontDesign))
                .foregroundStyle(.white.opacity(0.62))
                .lineLimit(1)
            switch phase {
            case .charging:
                Text(timerInterval: state.countdown, countsDown: true)
                    .font(.system(size: size, weight: .bold, design: theme.fontDesign))
                    .monospacedDigit()
                    .foregroundStyle(theme.accent)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: size * 4.4, alignment: .trailing)
            case .full, .likelyFull:
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: size * 0.95, weight: .bold))
                    .foregroundStyle(theme.accent)
            case .unplugged:
                Image(systemName: "powerplug")
                    .font(.system(size: size * 0.9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
    }

    private var label: LocalizedStringKey {
        switch phase {
        case .charging: return "Full at \(state.fullAt, style: .time)"
        case .full: return "Charged"
        case .likelyFull: return "Should be full"
        case .unplugged: return "Unplugged"
        }
    }
}

/// Lock Screen Live Activity face. The bar and countdown move on their own while Plugd is closed.
struct ChargeLockFace: View {
    let theme: PlugdTheme
    let state: ChargeAttributes.ContentState
    var stale = false

    var body: some View {
        let phase = state.phase(stale: stale)
        let lit = phase != .unplugged
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle().fill(RadialGradient(colors: [theme.accent.opacity(lit ? 0.55 : 0.18), .clear], center: .center, startRadius: 2, endRadius: 40))
                    if phase == .charging {
                        // A ring of light that keeps sweeping round the object while it charges.
                        Circle()
                            .strokeBorder(AngularGradient(colors: [theme.accent.opacity(0), theme.accent.opacity(0.15), theme.accent, .white], center: .center), lineWidth: 2.5)
                            .shadow(color: theme.accent, radius: 5)
                            .liveRotation(.seconds(3))
                    } else if phase != .unplugged {
                        Circle().strokeBorder(theme.accent, lineWidth: 2.5).shadow(color: theme.accent, radius: 6)
                    }
                    ChargeIslandIcon(theme: theme, icon: state.activityIcon)
                        .accessibilityHidden(true)
                        .shadow(color: .black.opacity(0.5), radius: 4, y: 3)
                        .padding(phase == .charging ? 6 : 8)
                        .saturation(lit ? 1 : 0.2)
                }
                .frame(width: 64, height: 64)

                // The number is the hero: big, heavy, tabular, no blur.
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(state.percent)")
                        .font(.system(size: 50, weight: .heavy, design: theme.fontDesign))
                        .contentTransition(.numericText(value: state.level))
                    Text("%")
                        .font(.system(size: 26, weight: .bold, design: theme.fontDesign))
                        .opacity(0.8)
                }
                .monospacedDigit()
                .foregroundStyle(.white)
                .shadow(color: theme.accent.opacity(lit ? 0.6 : 0), radius: 10)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

                Spacer(minLength: 0)
                ChargeLiveStatus(theme: theme, state: state, phase: phase)
            }
            ChargeLiveBar(theme: theme, state: state, phase: phase)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background {
            ZStack {
                // The theme's photo as frosted glass: heavily blurred and evenly tinted, so it reads as one clean panel.
                // Color.clear holds the card's size: a bare scaledToFill photo grew this background past the card,
                // and its dark tint showed as a square box over whatever sat above or below.
                if let img = theme.widgetPhoto(0) {
                    Color.clear.overlay {
                        Image(uiImage: img).resizable().scaledToFill().blur(radius: 36, opaque: true).saturation(1.1).opacity(0.4)
                    }
                }
                Color(hex: theme.palette.first ?? "000000").opacity(0.55)
                Color.black.opacity(lit ? 0.18 : 0.35)
                // Particles stay behind everything and fade out where the text and ring sit.
                if phase == .charging {
                    LiveAmbient(theme: theme, strength: 0.6)
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.12), location: 0.22),
                                                     .init(color: .black.opacity(0.12), location: 0.72), .init(color: .black, location: 1)],
                                             startPoint: .top, endPoint: .bottom))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(theme.accent.opacity(lit ? 0.35 : 0.12), lineWidth: 1))
    }
}

/// The charging card badge. The expanded Island still uses the theme object by default.
struct ChargeIslandIcon: View {
    let theme: PlugdTheme
    var icon: ChargeActivityIcon = .theme

    var body: some View {
        if icon == .theme, let img = Cutouts.image(theme, 1) ?? Cutouts.image(theme, 3) {
            Image(uiImage: img).resizable().interpolation(.high).scaledToFit()
        } else {
            Image(systemName: icon.systemImage).resizable().scaledToFit().foregroundStyle(theme.accent)
        }
    }
}
