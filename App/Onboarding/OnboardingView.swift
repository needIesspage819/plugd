import SwiftUI

/// First launch: 3 short pages, then pick a starting theme.
struct OnboardingView: View {
    @EnvironmentObject var app: AppState
    @State private var page = 0
    @State private var pick: String = ThemeLibrary.fallback.id

    private let pages: [(String, String, String)] = [
        ("paintpalette.fill", "Make it yours", "\(ThemeLibrary.gallery.count) ready themes, or build your own in a minute."),
        ("square.grid.2x2.fill", "Icons for 1,000 apps and real art themes", "Themed icons that open your real apps. Hide the names for a clean look."),
        ("bolt.fill", "Charging, upgraded", "Live % and time to full on your Lock Screen, plus a full-screen show when you plug in.")
    ]

    var body: some View {
        let t = ThemeLibrary.theme(id: pick, custom: app.customThemes)
        ZStack {
            ThemeArt(theme: t).ignoresSafeArea().animation(.smooth(duration: 0.6), value: pick)
            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                if page < pages.count {
                    let p = pages[page]
                    VStack(spacing: 14) {
                        if page == 0 {
                            Image("PlugdLogo").resizable().frame(width: 96, height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .shadow(color: .black.opacity(0.4), radius: 20, y: 10)
                        } else {
                            Image(systemName: p.0).font(.system(size: 52, weight: .bold)).foregroundStyle(.white)
                                .frame(width: 96, height: 96)
                                .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.ultraThinMaterial))
                        }
                        Text(p.1).font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        Text(p.2).font(.body).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                            .padding(.horizontal, 30)
                    }
                    .id(page)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                } else {
                    VStack(spacing: 14) {
                        Text("Pick a start").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        Text("You can change it any time.").foregroundStyle(.white.opacity(0.8))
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
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }

                HStack(spacing: 8) {
                    ForEach(0...pages.count, id: \.self) { i in
                        Capsule().fill(.white.opacity(i == page ? 1 : 0.35)).frame(width: i == page ? 22 : 8, height: 8)
                    }
                }
                .animation(.snappy, value: page)

                Button {
                    Haptics.tap()
                    if page < pages.count { withAnimation(.smooth) { page += 1 } }
                    else { app.apply(t); withAnimation { app.onboarded = true } }
                } label: { Text(page < pages.count ? "Next" : "Start with \(t.name)").frame(maxWidth: .infinity) }
                    .buttonStyle(PrimaryButtonStyle(theme: t.forcedDark))
                    .padding(.horizontal, 24)
                if page < pages.count {
                    Button("Skip") { withAnimation(.smooth) { page = pages.count } }
                        .foregroundStyle(.white.opacity(0.75))
                }
                Spacer().frame(height: 20)
            }
        }
        .preferredColorScheme(.dark)
        // "Show welcome again" should start on the theme you have, not reset it to the fallback.
        .onAppear { pick = app.themeID }
    }
}
