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

/// Widgets a theme puts on the home screen, drawn at any size.
struct ThemeWidgetView: View {
    enum Kind { case art, battery, date, wide }
    let theme: PlugdTheme
    let kind: Kind
    var level: Double = 0.64

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let r = min(w, h) * 0.22
            ZStack {
                switch kind {
                case .art:
                    if let img = theme.widgetPhoto(0) { PhotoArt(image: img, theme: theme, variant: theme.widgetPhotos.count > 0 || (theme.photos?.count ?? 0) > 1 ? 0 : 1) } else { ThemeArt(theme: theme, variant: 2) }
                case .wide:
                    ZStack(alignment: .leading) {
                        if let img = theme.widgetPhoto(1) { PhotoArt(image: img, theme: theme, variant: theme.widgetPhotos.count > 1 || (theme.photos?.count ?? 0) > 2 ? 0 : 2) } else { ThemeArt(theme: theme, variant: 3) }
                        LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                        VStack(alignment: .leading, spacing: h * 0.02) {
                            Text(Date().formatted(.dateTime.weekday(.wide)).uppercased())
                                .font(.system(size: h * 0.1, weight: .heavy, design: theme.fontDesign)).foregroundStyle(theme.accent)
                            Text(Date().formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()))
                                .font(.system(size: h * 0.36, weight: .bold, design: theme.fontDesign)).foregroundStyle(.white)
                                .minimumScaleFactor(0.5).lineLimit(1)
                            HStack(spacing: h * 0.04) {
                                Image(systemName: "bolt.fill")
                                Text("\(Int(level * 100))%")
                            }
                            .font(.system(size: h * 0.1, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
                        }
                        .padding(.leading, w * 0.07)
                    }
                case .battery:
                    theme.c0.opacity(0.82)
                    BatterySmallFace(theme: theme, level: level, charging: true, fullText: "Full in 34 min")
                        .frame(width: 158, height: 158).scaleEffect(w / 186)
                case .date:
                    theme.c0.opacity(0.82)
                    DateFace(theme: theme, date: Date())
                        .frame(width: 158, height: 158).scaleEffect(w / 186)
                }
            }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        }
    }
}

/// A small fake home screen in a theme, laid out like a real setup:
/// photo widget + battery, icons, a wide clock widget, more icons, dock.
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
            let big = icon * 2 + gap
            let apps = PreviewApps.list
            ZStack(alignment: .top) {
                if showWallpaper { ThemeArt(theme: theme) }
                VStack(spacing: icon * 0.36) {
                    Spacer().frame(height: g.size.height * 0.065)
                    HStack(spacing: gap) {
                        ThemeWidgetView(theme: theme, kind: .art, level: level).frame(width: big, height: big)
                        ThemeWidgetView(theme: theme, kind: .battery, level: level).frame(width: big, height: big)
                    }
                    iconRow(apps, from: 0, icon: icon, gap: gap)
                    iconRow(apps, from: 4, icon: icon, gap: gap)
                    ThemeWidgetView(theme: theme, kind: .wide, level: level).frame(width: w - pad * 2, height: big * 0.92)
                    iconRow(apps, from: 8, icon: icon, gap: gap)
                    Spacer(minLength: 0)
                    dock(apps: Array(apps.dropFirst(12).prefix(4)), icon: icon, width: w - pad)
                        .padding(.bottom, g.size.height * 0.022)
                }
                .padding(.horizontal, pad)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }

    private func iconRow(_ apps: [CatalogApp], from: Int, icon: CGFloat, gap: CGFloat) -> some View {
        HStack(spacing: showLabels ? max(0, gap - icon * 0.3) : gap) {
            ForEach(from..<from + 4, id: \.self) { i in
                if i < apps.count { appCell(apps[i], icon: icon) }
            }
        }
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
                Text(Date().formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()))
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
