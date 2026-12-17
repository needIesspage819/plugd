import SwiftUI
import WidgetKit
import AppIntents
import ActivityKit

@main
struct PlugdWidgetBundle: WidgetBundle {
    var body: some Widget {
        BatteryWidget()
        DateWidget()
        ArtWidget()
        StickerWidget()
        PowerObjectWidget()
        TileWidget()
        PhotoStackWidget()
        ChargeLiveActivity()
        ChargeControl()
    }
}

// MARK: - Config

struct ThemeWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Theme"
    static var description = IntentDescription("Pick the Plugd theme for this widget.")
    @Parameter(title: "Theme") var theme: ThemeEntity?
}

struct PlugdEntry: TimelineEntry {
    let date: Date
    let theme: PlugdTheme
    let level: Double?
    let charging: Bool
}

struct PlugdProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PlugdEntry {
        PlugdEntry(date: .now, theme: ThemeLibrary.fallback, level: 0.64, charging: true)
    }

    func snapshot(for configuration: ThemeWidgetIntent, in context: Context) async -> PlugdEntry {
        entry(configuration, date: .now, preview: context.isPreview)
    }

    func timeline(for configuration: ThemeWidgetIntent, in context: Context) async -> Timeline<PlugdEntry> {
        let now = Date()
        let entries = (0..<4).map { i in entry(configuration, date: now.addingTimeInterval(Double(i) * 900), preview: false) }
        return Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600)))
    }

    private func entry(_ c: ThemeWidgetIntent, date: Date, preview: Bool) -> PlugdEntry {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let raw = UIDevice.current.batteryLevel
        let state = UIDevice.current.batteryState
        let level: Double? = raw >= 0 ? Double(raw) : (preview ? 0.64 : nil)
        return PlugdEntry(date: date, theme: c.theme?.theme ?? ThemeEntity.current, level: level,
                          charging: state == .charging || state == .full || (preview && raw < 0))
    }
}

// MARK: - Widgets

struct BatteryWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdBattery", intent: ThemeWidgetIntent.self, provider: PlugdProvider()) { e in
            BatteryWidgetView(entry: e)
        }
        .configurationDisplayName("Battery")
        .description("Battery ring in your theme.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct BatteryWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PlugdEntry
    var body: some View {
        let t = entry.theme
        Group {
            switch family {
            case .systemMedium:
                BatteryMediumFace(theme: t, level: entry.level, charging: entry.charging)
            case .accessoryCircular:
                Gauge(value: entry.level ?? 0) {
                    Image(systemName: entry.charging ? "bolt.fill" : "battery.100")
                } currentValueLabel: {
                    Text("\(Int(((entry.level ?? 0) * 100).rounded()))")
                }
                .gaugeStyle(.accessoryCircular)
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Label(entry.charging ? "Charging" : "Battery", systemImage: entry.charging ? "bolt.fill" : "battery.100")
                        .font(.caption.weight(.semibold))
                    Text("\(Int(((entry.level ?? 0) * 100).rounded()))%").font(.title2.weight(.bold))
                    ProgressView(value: entry.level ?? 0)
                }
            case .accessoryInline:
                Label("\(Int(((entry.level ?? 0) * 100).rounded()))%", systemImage: entry.charging ? "bolt.fill" : "battery.100")
            default:
                BatterySmallFace(theme: t, level: entry.level, charging: entry.charging)
            }
        }
        .containerBackground(for: .widget) { t.c0 }
        .widgetURL(URL(string: "plugd://charge"))
    }
}

struct PowerObjectWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdPowerObject", intent: ThemeWidgetIntent.self, provider: PlugdProvider()) { e in
            ObjectBatteryFace(theme: e.theme, level: e.level, charging: e.charging)
                .containerBackground(for: .widget) {
                    if let wp = e.theme.wallPhoto(0) {
                        Image(uiImage: wp).resizable().scaledToFill().blur(radius: 12).overlay(Color.black.opacity(0.35))
                    } else { e.theme.c0 }
                }
                .widgetURL(URL(string: "plugd://charge"))
        }
        .configurationDisplayName("Power Object")
        .description("Your battery as the theme's real object: it fills with colour as you charge.")
        .supportedFamilies([.systemSmall, .systemLarge])
    }
}

struct DateWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdDate", intent: ThemeWidgetIntent.self, provider: PlugdProvider()) { e in
            DateFace(theme: e.theme, date: e.date)
                .containerBackground(for: .widget) { e.theme.c0 }
        }
        .configurationDisplayName("Date")
        .description("Big date in your theme.")
        .supportedFamilies([.systemSmall])
    }
}

struct ArtWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdArt", intent: ThemeWidgetIntent.self, provider: PlugdProvider()) { e in
            ArtFace(theme: e.theme, date: e.date)
                .containerBackground(for: .widget) {
                    // A widget photo, never the wallpaper itself, so it doesn't vanish into the home screen.
                    let n = Calendar.current.component(.hour, from: e.date)
                    if let img = e.theme.widgetPhoto(n) { PhotoArt(image: img, theme: e.theme, variant: 0) }
                    else { ThemeArt(theme: e.theme, variant: 2) }
                }
        }
        .configurationDisplayName("Theme art")
        .description("Your theme's art with the time.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

/// Real theme photos printed as instant photos and dropped in a loose pile. The top one changes every 15 minutes.
struct PhotoStackWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdPhotoStack", intent: ThemeWidgetIntent.self, provider: PlugdProvider()) { e in
            PhotoStackFace(theme: e.theme, date: e.date)
                .containerBackground(for: .widget) {
                    if let img = e.theme.wallPhoto(0) { Image(uiImage: img).resizable().scaledToFill().blur(radius: 14).overlay(Color.black.opacity(0.35)) }
                    else { e.theme.c0 }
                }
        }
        .configurationDisplayName("Photo pile")
        .description("Your theme's real photos as a pile of instant photos. The top one changes through the day.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct PhotoStackFace: View {
    let theme: PlugdTheme
    let date: Date
    @Environment(\.widgetFamily) private var family
    private var step: Int { let c = Calendar.current; return c.component(.hour, from: date) * 4 + c.component(.minute, from: date) / 15 }

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let n = family == .systemSmall ? 2 : 3
            let tilts: [Double] = [-11, 8, -3]
            let offs: [CGSize] = family == .systemSmall
                ? [CGSize(width: -s * 0.06, height: s * 0.03), CGSize(width: s * 0.05, height: -s * 0.02)]
                : [CGSize(width: -s * 0.55, height: s * 0.04), CGSize(width: s * 0.55, height: s * 0.02), .zero]
            let side = family == .systemSmall ? s * 0.7 : s * 0.66
            ZStack {
                ForEach(0..<n, id: \.self) { i in
                    Polaroid(image: theme.widgetPhoto(step + i), side: side, caption: i == n - 1 ? theme.name.lowercased() : nil, ink: theme.accent)
                        .rotationEffect(.degrees(tilts[i % 3] + Double((step * 7 + i * 3) % 5) - 2))
                        .offset(family == .systemLarge && i < 2 ? CGSize(width: offs[i].width * 0.45, height: (i == 0 ? -1 : 1) * s * 0.18) : offs[i])
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

private struct Polaroid: View {
    let image: UIImage?
    let side: CGFloat
    let caption: String?
    let ink: Color
    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let image { Image(uiImage: image).resizable().scaledToFill() } else { ink.opacity(0.4) }
            }
            .frame(width: side * 0.86, height: side * 0.86)
            .clipped()
            .padding(.top, side * 0.07)
            Text(caption ?? " ")
                .font(.system(size: side * 0.09, weight: .medium, design: .serif).italic())
                .foregroundStyle(Color(white: 0.2))
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(height: side * 0.17)
        }
        .frame(width: side)
        .background(Color(red: 0.98, green: 0.97, blue: 0.95))
        .overlay(alignment: .top) {
            Rectangle().fill(Color(red: 0.94, green: 0.9, blue: 0.8).opacity(0.75))
                .frame(width: side * 0.34, height: side * 0.09)
                .rotationEffect(.degrees(-4)).offset(y: -side * 0.04)
        }
        .shadow(color: .black.opacity(0.45), radius: side * 0.05, y: side * 0.03)
    }
}

/// The theme's floating real-photo object (cut-out, sticker, stamp, pin or instant photo).
/// In iOS's clear widget style the background drops away and it floats on the wallpaper.
struct StickerWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdSticker", intent: StickerIntent.self, provider: StickerProvider()) { e in
            StickerSpread(theme: e.theme, pop: e.pop)
                .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Sticker")
        .description("A real photo object for your theme. Pick its spot to blend it into your wallpaper.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

/// Small: one object. Medium: both of the theme's objects side by side, like stickers on the screen.
/// Large: the two objects scattered, the second one smaller and tilted.
struct StickerSpread: View {
    @Environment(\.widgetFamily) private var family
    let theme: PlugdTheme
    let pop: Bool
    var body: some View {
        let first = pop ? 3 : 1, second = pop ? 1 : 3
        if family == .systemSmall || Cutouts.image(theme, 3) == nil {
            StickerFace(theme: theme, variant: first)
        } else if family == .systemMedium {
            HStack(spacing: 0) {
                StickerFace(theme: theme, variant: first)
                StickerFace(theme: theme, variant: second).rotationEffect(.degrees(6)).scaleEffect(0.9)
            }
        } else {
            ZStack {
                StickerFace(theme: theme, variant: first).scaleEffect(0.78).offset(x: -40, y: -36)
                StickerFace(theme: theme, variant: second).scaleEffect(0.55).rotationEffect(.degrees(-8)).offset(x: 78, y: 96)
            }
        }
    }
}

struct TileWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdTile", intent: ThemeWidgetIntent.self, provider: PlugdProvider()) { e in
            TileFace(theme: e.theme)
                .containerBackground(for: .widget) {
                    if let img = Cutouts.image(e.theme, 2) {
                        Image(uiImage: img).resizable().interpolation(.high).scaledToFill()
                    } else {
                        ThemeArt(theme: e.theme, variant: 2)
                    }
                }
        }
        .configurationDisplayName("Art tile")
        .description("Your theme's real photo with big type.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

/// Full color: the tile is the background. Clear/tinted Home Screen drops backgrounds,
/// so the photo moves into the content and keeps its real colors.
struct TileFace: View {
    let theme: PlugdTheme
    @Environment(\.widgetRenderingMode) private var mode
    var body: some View {
        if mode == .fullColor {
            Color.clear
        } else if let img = Cutouts.image(theme, 2) {
            Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).interpolation(.high).scaledToFill()
        }
    }
}

// MARK: - Live Activity

struct ChargeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChargeAttributes.self) { ctx in
            let t = ThemeLibrary.theme(id: ctx.attributes.themeName).forcedDark
            ChargeLockFace(theme: t, state: ctx.state)
                .activityBackgroundTint(Color.black.opacity(0.6))
                .activitySystemActionForegroundColor(t.accent)
        } dynamicIsland: { ctx in
            let t = ThemeLibrary.theme(id: ctx.attributes.themeName).forcedDark
            let s = ctx.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(Int((s.level * 100).rounded()))%", systemImage: "bolt.fill")
                        .font(.title3.weight(.bold)).foregroundStyle(t.accent)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: s.updatedAt...max(s.fullAt, s.updatedAt.addingTimeInterval(1)), countsDown: true)
                        .font(.title3.weight(.bold)).monospacedDigit().multilineTextAlignment(.trailing)
                        .frame(maxWidth: 90)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(timerInterval: s.fillStart...max(s.fullAt, s.fillStart.addingTimeInterval(1)), countsDown: false) {
                        EmptyView()
                    } currentValueLabel: { EmptyView() }
                        .tint(t.accent)
                }
            } compactLeading: {
                Image(systemName: "bolt.fill").foregroundStyle(t.accent)
            } compactTrailing: {
                Text("\(Int((s.level * 100).rounded()))%").font(.caption.weight(.bold)).monospacedDigit()
            } minimal: {
                Image(systemName: "bolt.fill").foregroundStyle(t.accent)
            }
            .widgetURL(URL(string: "plugd://charge"))
        }
    }
}

// MARK: - Control Center

struct ChargeControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "PlugdChargeControl") {
            ControlWidgetButton(action: OpenChargeIntent()) {
                Label("Plugd Charge", systemImage: "bolt.fill")
            }
        }
        .displayName("Charging Screen")
        .description("Opens Plugd's charging show.")
    }
}
