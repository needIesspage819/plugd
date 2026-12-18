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
        MoreWidgets().body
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
        // One entry a minute so the time stays right; a fresh battery read every half hour.
        let entries = minuteMarks(30).map { entry(configuration, date: $0, preview: false) }
        return Timeline(entries: entries, policy: .atEnd)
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
            Button(intent: TapIntent(kind: "art")) {
                ZStack {
                    ArtPhotoWhenBare(theme: e.theme, n: Calendar.current.component(.hour, from: e.date) + TapStore.count("art"))
                    LiveAmbient(theme: e.theme)
                    ArtFace(theme: e.theme, date: e.date).padding()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
                .containerBackground(for: .widget) {
                    // A widget photo, never the wallpaper itself, so it doesn't vanish into the home screen.
                    let n = Calendar.current.component(.hour, from: e.date) + TapStore.count("art")
                    if let img = e.theme.widgetPhoto(n) { PhotoArt(image: img, theme: e.theme, variant: 0) }
                    else { ThemeArt(theme: e.theme, variant: 2) }
                }
        }
        .configurationDisplayName("Theme art")
        .description("Your theme's art with the time. Tap it for the next photo.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

/// StandBy and the tinted/clear Home Screen drop widget backgrounds; then the photo moves into the content
/// so Theme art isn't just a time on black.
struct ArtPhotoWhenBare: View {
    let theme: PlugdTheme
    let n: Int
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    var body: some View {
        if !showsBackground, let img = theme.widgetPhoto(n) {
            // In an overlay so the filled photo can't push the widget's layout wider than the widget.
            Color.clear
                .overlay { Image(uiImage: img).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill() }
                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .center, endPoint: .bottom))
                .clipped()
        }
    }
}

/// Real theme photos printed as instant photos and dropped in a loose pile. The top one changes every 15 minutes.
struct PhotoStackWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdPhotoStack", intent: ThemeWidgetIntent.self, provider: PlugdProvider()) { e in
            Button(intent: TapIntent(kind: "pile")) {
                PhotoStackFace(theme: e.theme, date: e.date, taps: TapStore.count("pile"))
            }
            .buttonStyle(.plain)
                .containerBackground(for: .widget) {
                    if let img = e.theme.wallPhoto(0) { Image(uiImage: img).resizable().scaledToFill().blur(radius: 14).overlay(Color.black.opacity(0.35)) }
                    else { e.theme.c0 }
                }
        }
        .configurationDisplayName("Photo pile")
        .description("Your theme's real photos as a pile of instant photos. The top one changes through the day; tap for the next.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

/// The theme's floating real-photo object (cut-out, sticker, stamp, pin or instant photo).
/// In iOS's clear widget style the background drops away and it floats on the wallpaper.
struct StickerWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdSticker", intent: StickerIntent.self, provider: StickerProvider()) { e in
            ZStack {
                LiveAmbient(theme: e.theme, strength: 0.85)
                StickerSpread(theme: e.theme, pop: e.pop)
            }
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
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    var body: some View {
        if mode == .fullColor && showsBackground {
            Color.clear
        } else if let img = Cutouts.image(theme, 2) {
            Image(uiImage: img).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor).scaledToFill()
        }
    }
}

// MARK: - Live Activity

struct ChargeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChargeAttributes.self) { ctx in
            let t = ThemeLibrary.theme(id: ctx.attributes.themeName).forcedDark
            ChargeLockFace(theme: t, state: ctx.state)
                .activityBackgroundTint(Color.black.opacity(0.72))
                .activitySystemActionForegroundColor(t.accent)
        } dynamicIsland: { ctx in
            let t = ThemeLibrary.theme(id: ctx.attributes.themeName).forcedDark
            let s = ctx.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        ChargeIslandIcon(theme: t).frame(width: 34, height: 34)
                        Text("\(Int((s.level * 100).rounded()))%")
                            .font(.title3.weight(.heavy)).monospacedDigit().foregroundStyle(t.accent)
                    }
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
                ChargeIslandIcon(theme: t).frame(width: 22, height: 22)
            } compactTrailing: {
                Text("\(Int((s.level * 100).rounded()))%").font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(t.accent)
            } minimal: {
                ProgressView(timerInterval: s.fillStart...max(s.fullAt, s.fillStart.addingTimeInterval(1)), countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    Image(systemName: "bolt.fill").font(.system(size: 9, weight: .bold))
                }
                .progressViewStyle(.circular).tint(t.accent)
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
