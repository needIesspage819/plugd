import SwiftUI

/// First launch: pick a theme in one step, without prompts or Home Screen changes.
struct OnboardingView: View {
    @EnvironmentObject var app: AppState
    @State private var pick: String = ThemeLibrary.fallback.id

    var body: some View {
        let t = ThemeLibrary.theme(id: pick, custom: app.customThemes)
        ZStack {
            ThemeArt(theme: t).ignoresSafeArea().animation(.smooth(duration: 0.6), value: pick)
            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                VStack(spacing: 14) {
                    Text("Choose a theme").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text("For Plugd, charging and compatible widgets. Your apps stay in place.")
                        .multilineTextAlignment(.center).padding(.horizontal, 24).foregroundStyle(.white.opacity(0.8))
                    ScrollView(.horizontal, showsIndicators: false) {
                        // Lazy: 80+ full-size theme photos at once can get the app killed on first launch.
                        LazyHStack(spacing: 12) {
                            ForEach(ThemeLibrary.gallery) { th in
                                Button { Haptics.select(); pick = th.id } label: {
                                    VStack(spacing: 6) {
                                        ThemeArt(theme: th).frame(width: 90, height: 150)
                                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                .strokeBorder(.white, lineWidth: pick == th.id ? 3 : 0))
                                        Text(th.name).font(.caption.weight(.semibold)).foregroundStyle(.white).lineLimit(1).frame(width: 90)
                                    }
                                }
                                .buttonStyle(PressStyle())
                                .accessibilityLabel(th.name)
                                .accessibilityAddTraits(pick == th.id ? .isSelected : [])
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }
                Button {
                    Haptics.tap()
                    app.apply(t)
                    withAnimation { app.onboarded = true }
                } label: { Text("Use \(t.name)").frame(maxWidth: .infinity) }
                .buttonStyle(PrimaryButtonStyle(theme: t.forcedDark))
                .accessibilityIdentifier("plugd.welcome.apply")
                .padding(.horizontal, 24)
                Spacer().frame(height: 20)
            }
        }
        .preferredColorScheme(.dark)
        // "Show welcome again" should start on the theme you have, not reset it to the fallback.
        .onAppear { pick = app.themeID }
    }
}
