import SwiftUI

/// Apps shown on preview home screens.
@MainActor
enum PreviewApps {
    static var list: [CatalogApp] {
        let picked = IconStore.shared.selectedApps
        if picked.count >= 20 { return Array(picked.prefix(24)) }
        let pop = AppCatalog.all.filter { $0.popular }
        return Array((picked + pop.filter { p in !picked.contains(where: { $0.id == p.id }) }).prefix(24))
    }
}

/// A small fake home screen in a theme. Scales to any width.
struct HomeScreenMock: View {
    let theme: PlugdTheme
    var showWallpaper = true
    var showLabels = true
    var level: Double = 0.64

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let pad = w * 0.075
            let icon = (w - pad * 2) / 4 * 0.70
            let gap = (w - pad * 2 - icon * 4) / 3
            let apps = PreviewApps.list
            ZStack(alignment: .top) {
                if showWallpaper { ThemeArt(theme: theme) }
                VStack(spacing: icon * 0.42) {
                    Spacer().frame(height: g.size.height * 0.07)
                    HStack(spacing: gap) {
                        widgetTile(size: icon * 2 + gap) {
                            BatterySmallFace(theme: theme, level: level, charging: true, fullText: "Full in 34 min")
                        }
                        widgetTile(size: icon * 2 + gap) {
                            DateFace(theme: theme, date: Date())
                        }
                    }
                    ForEach(0..<3, id: \.self) { row in
                        HStack(spacing: gap) {
                            ForEach(0..<4, id: \.self) { col in
                                let i = row * 4 + col
                                if i < apps.count { appCell(apps[i], icon: icon) }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    dock(apps: Array(apps.dropFirst(12).prefix(4)), icon: icon, width: w - pad)
                        .padding(.bottom, g.size.height * 0.025)
                }
                .padding(.horizontal, pad)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }

    private func widgetTile<C: View>(size: CGFloat, @ViewBuilder content: () -> C) -> some View {
        content()
            .scaleEffect(size / 158)
            .frame(width: 158, height: 158)
            .padding(14)
            .frame(width: 158 + 28, height: 158 + 28)
            .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(theme.c0.opacity(0.78)))
            .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
            .scaleEffect(size / 186)
            .frame(width: size, height: size)
    }

    private func appCell(_ app: CatalogApp, icon: CGFloat) -> some View {
        VStack(spacing: icon * 0.08) {
            ThemedIcon(app: app, theme: theme, size: icon, custom: IconStore.shared.photos[app.id], monogram: IconStore.shared.saved.monogram)
            if showLabels {
                Text(app.name)
                    .font(.system(size: max(5, icon * 0.17), weight: .medium))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.4), radius: 2)
                    .lineLimit(1)
                    .frame(width: icon * 1.3)
            }
        }
    }

    private func dock(apps: [CatalogApp], icon: CGFloat, width: CGFloat) -> some View {
        HStack(spacing: (width - icon * 4) / 5) {
            ForEach(apps) { app in ThemedIcon(app: app, theme: theme, size: icon) }
        }
        .padding(.vertical, icon * 0.22)
        .frame(width: width)
        .background(RoundedRectangle(cornerRadius: icon * 0.6, style: .continuous).fill(.ultraThinMaterial).opacity(0.85))
    }
}

/// Fake Lock Screen with big clock and the charge Live Activity.
struct LockScreenMock: View {
    let theme: PlugdTheme
    var showActivity = true

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            VStack(spacing: 0) {
                Spacer().frame(height: g.size.height * 0.08)
                Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.system(size: w * 0.05, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(.white.opacity(0.9))
                Text(Date().formatted(date: .omitted, time: .shortened).replacingOccurrences(of: " AM", with: "").replacingOccurrences(of: " PM", with: ""))
                    .font(.system(size: w * 0.26, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.2), radius: 10)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Spacer()
                if showActivity {
                    ChargeLockFace(theme: theme, state: ChargeMath.state(level: 0.64, rate: 0.011, charging: true))
                        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color.black.opacity(0.55)))
                        .padding(.horizontal, w * 0.035)
                        .padding(.bottom, g.size.height * 0.2)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// Phone frame around a preview.
struct PhoneFrame<Content: View>: View {
    var corner: CGFloat = 34
    @ViewBuilder var content: Content
    var body: some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.black.opacity(0.9), lineWidth: corner * 0.18))
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 22, y: 12)
    }
}
