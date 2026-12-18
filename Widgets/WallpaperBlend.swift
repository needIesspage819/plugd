import SwiftUI
import WidgetKit
import AppIntents

/// Where a widget sits on the Home Screen, so its background can be the exact slice of
/// wallpaper behind it. The widget then looks see-through and its sticker floats.
enum WidgetSpot: String, AppEnum {
    case off, topLeft, topRight, middleLeft, middleRight, bottomLeft, bottomRight, top, middle, bottom
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Spot on Home Screen"
    static var caseDisplayRepresentations: [WidgetSpot: DisplayRepresentation] = [
        .off: "Off (plain)", .topLeft: "Top left", .topRight: "Top right",
        .middleLeft: "Middle left", .middleRight: "Middle right",
        .bottomLeft: "Bottom left", .bottomRight: "Bottom right",
        .top: "Top row (wide)", .middle: "Middle row (wide)", .bottom: "Bottom row (wide)"
    ]
    /// Left and top edge as a share of screen width / height. Same on every tall iPhone (19.5:9).
    var origin: CGPoint? {
        let l = 0.0667, r = 0.528, t = 0.0910, m = 0.3235, b = 0.5557
        switch self {
        case .off: return nil
        case .topLeft: return CGPoint(x: l, y: t)
        case .topRight: return CGPoint(x: r, y: t)
        case .middleLeft: return CGPoint(x: l, y: m)
        case .middleRight: return CGPoint(x: r, y: m)
        case .bottomLeft: return CGPoint(x: l, y: b)
        case .bottomRight: return CGPoint(x: r, y: b)
        case .top: return CGPoint(x: l, y: t)
        case .middle: return CGPoint(x: l, y: m)
        case .bottom: return CGPoint(x: l, y: b)
        }
    }
}

struct StickerIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Sticker"
    static var description = IntentDescription("Pick the theme, and where the widget sits to make it see-through.")
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Second look", description: "Pop-out frame, or the hero for comic themes.", default: false) var pop: Bool
    @Parameter(title: "Blend with wallpaper", default: .off) var spot: WidgetSpot
    @Parameter(title: "Nudge right", default: 0, controlStyle: .stepper, inclusiveRange: (-40, 40)) var nudgeX: Int
    @Parameter(title: "Nudge down", default: 0, controlStyle: .stepper, inclusiveRange: (-40, 40)) var nudgeY: Int
}

/// The slice of the theme's wallpaper that sits behind the widget.
struct WallpaperSlice: View {
    let image: UIImage
    let spot: WidgetSpot
    let family: WidgetFamily
    let nudge: CGSize
    var body: some View {
        GeometryReader { g in
            if let o = spot.origin {
                let share = family == .systemSmall ? 0.405 : 0.867       // widget width / screen width
                let W = g.size.width / share
                let H = W * image.size.height / max(image.size.width, 1)
                Image(uiImage: image).resizable()
                    .widgetAccentedRenderingMode(.fullColor)
                    .frame(width: W, height: H)
                    .offset(x: -o.x * W - nudge.width, y: -o.y * H - nudge.height)
                    .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
                    .clipped()
            }
        }
    }
}

struct StickerProvider: AppIntentTimelineProvider {
    struct Entry: TimelineEntry { let date: Date; let theme: PlugdTheme; let spot: WidgetSpot; let nudge: CGSize; var pop = false }
    func placeholder(in context: Context) -> Entry { Entry(date: .now, theme: ThemeLibrary.fallback, spot: .off, nudge: .zero) }
    func snapshot(for c: StickerIntent, in context: Context) async -> Entry { entry(c) }
    func timeline(for c: StickerIntent, in context: Context) async -> Timeline<Entry> { Timeline(entries: [entry(c)], policy: .never) }
    func entry(_ c: StickerIntent, at date: Date = .now) -> Entry {
        Entry(date: date, theme: c.theme?.theme ?? ThemeEntity.current,
              spot: c.spot, nudge: CGSize(width: c.nudgeX, height: c.nudgeY), pop: c.pop)
    }
}

/// Same as the sticker provider, but redraws at every midnight (desk calendar).
struct DayStickerProvider: AppIntentTimelineProvider {
    typealias Entry = StickerProvider.Entry
    private let base = StickerProvider()
    func placeholder(in context: Context) -> Entry { base.placeholder(in: context) }
    func snapshot(for c: StickerIntent, in context: Context) async -> Entry { base.entry(c) }
    func timeline(for c: StickerIntent, in context: Context) async -> Timeline<Entry> {
        let cal = Calendar.current
        let days = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: cal.startOfDay(for: .now)) }
        let entries = [base.entry(c)] + days.dropFirst().map { base.entry(c, at: $0) }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

/// The start of this minute and each minute after it, for `count` minutes. Clock faces draw their hands
/// from the entry date, so every entry has to sit exactly on a minute (bySetting: .second can land in the future).
func minuteMarks(_ count: Int = 60, from now: Date = .now) -> [Date] {
    let start = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
    return (0..<count).map { start.addingTimeInterval(Double($0) * 60) }
}

/// Sticker provider with one entry a minute for the next hour (alarm clock hands, neon clock).
struct MinuteStickerProvider: AppIntentTimelineProvider {
    typealias Entry = StickerProvider.Entry
    private let base = StickerProvider()
    func placeholder(in context: Context) -> Entry { base.placeholder(in: context) }
    func snapshot(for c: StickerIntent, in context: Context) async -> Entry { base.entry(c) }
    func timeline(for c: StickerIntent, in context: Context) async -> Timeline<Entry> {
        let entries = minuteMarks().map { base.entry(c, at: $0) }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

/// Sticker provider with one entry an hour for the next day (instant camera prints).
struct HourStickerProvider: AppIntentTimelineProvider {
    typealias Entry = StickerProvider.Entry
    private let base = StickerProvider()
    func placeholder(in context: Context) -> Entry { base.placeholder(in: context) }
    func snapshot(for c: StickerIntent, in context: Context) async -> Entry { base.entry(c) }
    func timeline(for c: StickerIntent, in context: Context) async -> Timeline<Entry> {
        let cal = Calendar.current
        let start = cal.dateInterval(of: .hour, for: .now)?.start ?? .now
        let entries = [base.entry(c)] + (1..<24).compactMap { cal.date(byAdding: .hour, value: $0, to: start) }.map { base.entry(c, at: $0) }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

/// See-through background when a spot is picked, else a soft wash of the theme color.
struct StickerBackground: View {
    let entry: StickerProvider.Entry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        if entry.spot != .off, let wall = entry.theme.wallPhoto(0) {
            WallpaperSlice(image: wall, spot: entry.spot, family: family, nudge: entry.nudge)
        } else {
            entry.theme.c0.opacity(0.35)
        }
    }
}
