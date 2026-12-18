import SwiftUI

// Live Activity faces. In Shared so the app can show them as previews.

/// Lock Screen Live Activity face. Moves on its own while Plugd is closed.
struct ChargeLockFace: View {
    let theme: PlugdTheme
    let state: ChargeAttributes.ContentState

    private var pct: Int { Int((state.level * 100).rounded()) }
    private var span: ClosedRange<Date> { state.fillStart...max(state.fullAt, state.fillStart.addingTimeInterval(1)) }

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle().fill(RadialGradient(colors: [theme.accent.opacity(0.55), .clear], center: .center, startRadius: 2, endRadius: 40))
                    if state.isCharging {
                        // A ring of light that keeps sweeping round the object while it charges.
                        Circle()
                            .strokeBorder(AngularGradient(colors: [theme.accent.opacity(0), theme.accent.opacity(0.15), theme.accent, .white], center: .center), lineWidth: 2.5)
                            .shadow(color: theme.accent, radius: 5)
                            .liveRotation(.seconds(3))
                    }
                    if let img = Cutouts.image(theme, 1) ?? Cutouts.image(theme, 3) {
                        Image(uiImage: img).resizable().interpolation(.high).scaledToFit()
                            .shadow(color: .black.opacity(0.5), radius: 4, y: 3)
                    } else {
                        Image(systemName: "bolt.fill").font(.system(size: 30, weight: .bold)).foregroundStyle(theme.accent)
                    }
                }
                .frame(width: 68, height: 68)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: state.isCharging ? "bolt.fill" : "bolt.slash.fill")
                        Text(state.isCharging ? state.speed + " charge" : "Not charging")
                    }
                    .font(.system(size: 11, weight: .bold, design: theme.fontDesign))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(theme.accent.opacity(0.22)))
                    .foregroundStyle(theme.accent)
                    Text("\(pct)%")
                        .font(.system(size: 42, weight: .heavy, design: theme.fontDesign))
                        .monospacedDigit().foregroundStyle(.white)
                        .shadow(color: theme.accent.opacity(0.6), radius: 8)
                }
                Spacer(minLength: 0)
                if state.isCharging {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("Full in")
                            .font(.system(size: 11, weight: .semibold, design: theme.fontDesign))
                            .foregroundStyle(.white.opacity(0.6))
                        Text(timerInterval: state.updatedAt...max(state.fullAt, state.updatedAt.addingTimeInterval(1)), countsDown: true)
                            .font(.system(size: 24, weight: .bold, design: theme.fontDesign))
                            .monospacedDigit()
                            .foregroundStyle(theme.accent)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 110, alignment: .trailing)
                    }
                }
            }
            ProgressView(timerInterval: span, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .tint(LinearGradient(colors: [Color(hex: theme.palette.last ?? theme.accentHex), theme.accent], startPoint: .leading, endPoint: .trailing))
            .scaleEffect(x: 1, y: 1.6, anchor: .center)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background {
            ZStack {
                // The theme's own photo, softened, so the Lock Screen card feels like part of the theme.
                // The theme's photo as frosted glass: heavily blurred and evenly tinted, so it reads as one clean panel.
                if let img = theme.widgetPhoto(0) {
                    Image(uiImage: img).resizable().scaledToFill().blur(radius: 36, opaque: true).saturation(1.1).opacity(0.4)
                }
                Color(hex: theme.palette.first ?? "000000").opacity(0.55)
                Color.black.opacity(0.18)
                // Particles stay behind everything and fade out where the text and ring sit.
                if state.isCharging {
                    LiveAmbient(theme: theme, strength: 0.6)
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.12), location: 0.22),
                                                     .init(color: .black.opacity(0.12), location: 0.72), .init(color: .black, location: 1)],
                                             startPoint: .top, endPoint: .bottom))
                }
            }
            .clipped()
        }
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(theme.accent.opacity(0.35), lineWidth: 1))
    }
}

/// Small theme object for the Dynamic Island.
struct ChargeIslandIcon: View {
    let theme: PlugdTheme
    var body: some View {
        if let img = Cutouts.image(theme, 1) {
            Image(uiImage: img).resizable().interpolation(.high).scaledToFit()
        } else {
            Image(systemName: "bolt.fill").foregroundStyle(theme.accent)
        }
    }
}
