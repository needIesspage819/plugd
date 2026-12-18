import SwiftUI
import UIKit
import WidgetKit
import AppIntents

/// Second widget group (WidgetBundle takes at most 10 per body).
struct MoreWidgets: WidgetBundle {
    var body: some Widget {
        ClockWidget()
        CountdownWidget()
        ShelfWidget()
        DeskCalendarWidget()
        AlarmClockWidget()
        CorkBoardWidget()
        GarlandWidget()
        RecordPlayerWidget()
        PowerJarWidget()
        ExtraWidgets().body
    }
}

/// Overflow bundle (a WidgetBundle body holds at most 10 widgets).
struct ExtraWidgets: WidgetBundle {
    var body: some Widget {
        InstantCameraWidget()
        PopOutWidget()
        StickyNoteWidget()
        RetroTVWidget()
        WeatherWindowWidget()
        ChecklistWidget()
        HabitJarWidget()
        SnowGlobeWidget()
        ShelfWallWidget()
        NeonSignWidget()
        LavaLampWidget()
        AdventWidget()
        HandheldWidget()
        FishTankWidget()
        CandleWidget()
        PlantWidget()
    }
}

// MARK: - Shelf

/// A floating wall shelf with the theme's two real objects standing on it. Wide, so it fits the medium size.
struct ShelfWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdShelf", intent: StickerIntent.self, provider: StickerProvider()) { e in
            ShelfFace(theme: e.theme)
                .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Shelf")
        .description("Your theme's objects on a little floating shelf. Pick its spot to blend it into your wallpaper.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct DeskCalendarWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdDeskCalendar", intent: StickerIntent.self, provider: DayStickerProvider()) { e in
            DatePadFace(theme: e.theme, date: e.date)
                .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Desk calendar")
        .description("A tear-off paper calendar with your theme's photo on top. Turns the page at midnight.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct AlarmClockWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdAlarmClock", intent: StickerIntent.self, provider: MinuteStickerProvider()) { e in
            AlarmClockFace(theme: e.theme, date: e.date)
                .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Alarm clock")
        .description("A twin-bell desk clock with your theme's photo on the dial. The hands keep time.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct CorkBoardWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdCorkBoard", intent: StickerIntent.self, provider: StickerProvider()) { e in
            CorkBoardFace(theme: e.theme)
                .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Cork board")
        .description("A framed cork board with your theme's photos pinned and taped on it.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

struct GarlandWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdGarland", intent: StickerIntent.self, provider: StickerProvider()) { e in
            GarlandFace(theme: e.theme)
                .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Photo garland")
        .description("Your theme's photos as instant prints, pegged to a string of tiny lights.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct RecordPlayerWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdRecordPlayer", intent: StickerIntent.self, provider: StickerProvider()) { e in
            RecordPlayerFace(theme: e.theme)
                .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Record player")
        .description("A wooden turntable spinning your theme, with its album sleeve beside it.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

// MARK: - Clock

struct ClockEntry: TimelineEntry { let date: Date; let theme: PlugdTheme }

/// One entry a minute for the next hour, so the hands move.
struct ClockProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ClockEntry { ClockEntry(date: .now, theme: ThemeLibrary.fallback) }
    func snapshot(for c: ThemeWidgetIntent, in context: Context) async -> ClockEntry {
        ClockEntry(date: .now, theme: c.theme?.theme ?? ThemeEntity.current)
    }
    func timeline(for c: ThemeWidgetIntent, in context: Context) async -> Timeline<ClockEntry> {
        let t = c.theme?.theme ?? ThemeEntity.current
        let entries = minuteMarks().map { ClockEntry(date: $0, theme: t) }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

struct ClockWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdClock", intent: ThemeWidgetIntent.self, provider: ClockProvider()) { e in
            ClockWidgetView(entry: e)
                .containerBackground(for: .widget) {
                    if let img = e.theme.widgetPhoto(1) {
                        Image(uiImage: img).resizable().scaledToFill().blur(radius: 10).overlay(Color.black.opacity(0.4))
                    } else { e.theme.c0 }
                }
        }
        .configurationDisplayName("Clock")
        .description("An analog clock with your theme's real photo as the face. Also on the Lock Screen.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

private struct ClockWidgetView: View {
    let entry: ClockEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        if family == .accessoryCircular {
            LockClockFace(date: entry.date)
        } else {
            ClockFace(theme: entry.theme, date: entry.date)
        }
    }
}

/// Lock Screen analog clock: the system tints it, so it is plain shapes on the frosted round.
private struct LockClockFace: View {
    let date: Date
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                AccessoryWidgetBackground()
                ForEach(0..<12, id: \.self) { i in
                    Capsule()
                        .fill(.white.opacity(i % 3 == 0 ? 1 : 0.55))
                        .frame(width: s * (i % 3 == 0 ? 0.045 : 0.028), height: s * (i % 3 == 0 ? 0.11 : 0.06))
                        .offset(y: -s * 0.39)
                        .rotationEffect(.degrees(Double(i) * 30))
                }
                TickHand(kind: .hour, size: s * 1.05, date: date)
                TickHand(kind: .minute, size: s * 1.05, date: date)
                Circle().fill(.white).frame(width: s * 0.09)
            }
            .frame(width: s, height: s)
            .position(x: g.size.width / 2, y: g.size.height / 2)
        }
        .widgetAccentable()
    }
}

// MARK: - Countdown

enum CountdownEvent: String, AppEnum {
    case auto, christmas, newYear, valentines, halloween, birthday
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Countdown to"
    static var caseDisplayRepresentations: [CountdownEvent: DisplayRepresentation] = [
        .auto: "Next holiday", .christmas: "Christmas", .newYear: "New Year",
        .valentines: "Valentine's Day", .halloween: "Halloween", .birthday: "My date (below)"
    ]
}

struct CountdownIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Countdown"
    static var description = IntentDescription("Days until a holiday or your own date.")
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Countdown to", default: .auto) var event: CountdownEvent
    @Parameter(title: "My date") var custom: Date?
    @Parameter(title: "My title", default: "Big day") var title: String
}

struct CountdownEntry: TimelineEntry {
    let date: Date
    let theme: PlugdTheme
    let target: Date
    let title: String
}

struct CountdownProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry {
        let (d, t) = Self.next(.christmas, custom: nil, title: "", from: .now)
        return CountdownEntry(date: .now, theme: ThemeLibrary.fallback, target: d, title: t)
    }
    func snapshot(for c: CountdownIntent, in context: Context) async -> CountdownEntry { entry(c, at: .now) }
    func timeline(for c: CountdownIntent, in context: Context) async -> Timeline<CountdownEntry> {
        let cal = Calendar.current
        let midnight = cal.startOfDay(for: .now).addingTimeInterval(86_400)
        let entries = [entry(c, at: .now), entry(c, at: midnight), entry(c, at: midnight.addingTimeInterval(86_400))]
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func entry(_ c: CountdownIntent, at date: Date) -> CountdownEntry {
        let (d, t) = Self.next(c.event, custom: c.custom, title: c.title, from: date)
        return CountdownEntry(date: date, theme: c.theme?.theme ?? ThemeEntity.current, target: d, title: t)
    }

    /// The next time the event happens, counting today as day 0.
    static func next(_ e: CountdownEvent, custom: Date?, title: String, from now: Date) -> (Date, String) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        func upcoming(_ month: Int, _ day: Int) -> Date {
            let y = cal.component(.year, from: today)
            for year in [y, y + 1] {
                if let d = cal.date(from: DateComponents(year: year, month: month, day: day)), d >= today { return d }
            }
            return today
        }
        switch e {
        case .christmas: return (upcoming(12, 25), "Christmas")
        case .newYear: return (upcoming(1, 1), "New Year")
        case .valentines: return (upcoming(2, 14), "Valentine's")
        case .halloween: return (upcoming(10, 31), "Halloween")
        case .birthday:
            guard let custom else { return (upcoming(12, 25), "Christmas") }
            let c = cal.dateComponents([.month, .day], from: custom)
            let fixed = cal.startOfDay(for: custom)
            // A date in the future counts down once; a past date repeats every year (birthdays).
            let d = fixed >= today ? fixed : upcoming(c.month ?? 1, c.day ?? 1)
            return (d, title.isEmpty ? "Big day" : title)
        case .auto:
            let all = [(upcoming(12, 25), "Christmas"), (upcoming(1, 1), "New Year"),
                       (upcoming(2, 14), "Valentine's"), (upcoming(10, 31), "Halloween")]
            return all.min { $0.0 < $1.0 } ?? all[0]
        }
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdCountdown", intent: CountdownIntent.self, provider: CountdownProvider()) { e in
            CountdownFace(entry: e)
                .containerBackground(for: .widget) {
                    if let img = e.theme.widgetPhoto(2) {
                        Image(uiImage: img).resizable().scaledToFill()
                            .overlay(LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom))
                    } else { e.theme.c0 }
                }
        }
        .configurationDisplayName("Countdown")
        .description("Days until Christmas, New Year or your own date, on your theme's photo.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct CountdownFace: View {
    let entry: CountdownEntry
    @Environment(\.widgetFamily) private var family

    private var days: Int {
        let cal = Calendar.current
        return max(0, cal.dateComponents([.day], from: cal.startOfDay(for: entry.date), to: entry.target).day ?? 0)
    }
    private var label: String {
        days == 0 ? entry.title : days == 1 ? "\(entry.title) in" : "days until \(entry.title)"
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(days == 0 ? "\(entry.title) today" : days == 1 ? "\(entry.title) tomorrow" : "\(days) days to \(entry.title)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                Text(label).font(.caption.weight(.semibold)).lineLimit(1)
                if days == 1 {
                    Text(entry.target, style: .timer).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                } else {
                    Text(days == 0 ? "Today" : "\(days)").font(.system(size: 30, weight: .bold, design: .rounded))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            CountdownBig(theme: entry.theme, days: days, label: label, object: family == .systemMedium, target: entry.target)
        }
    }
}

// MARK: - Power jar

/// Battery as a glass jar that fills with the theme's photo as you charge.
struct PowerJarWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdPowerJar", intent: ThemeWidgetIntent.self, provider: PlugdProvider()) { e in
            PowerJarFace(theme: e.theme, level: e.level, charging: e.charging)
                .containerBackground(for: .widget) {
                    if let wp = e.theme.wallPhoto(0) {
                        Image(uiImage: wp).resizable().scaledToFill().blur(radius: 12).overlay(Color.black.opacity(0.35))
                    } else { e.theme.c0 }
                }
                .widgetURL(URL(string: "plugd://charge"))
        }
        .configurationDisplayName("Power jar")
        .description("Your battery as a glass jar that fills up with your theme as you charge.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

// MARK: - Tap to change

/// Tap counts for widgets you can tap to flip (TV channel, camera snap), in the widget's own storage.
enum TapStore {
    static func count(_ kind: String) -> Int { UserDefaults.standard.integer(forKey: "plugd.tap." + kind) }
    static func add(_ kind: String) { UserDefaults.standard.set(count(kind) + 1, forKey: "plugd.tap." + kind) }
}

struct TapIntent: AppIntent {
    static var title: LocalizedStringResource = "Next photo"
    static var isDiscoverable = false
    @Parameter(title: "Widget") var kind: String
    init() {}
    init(kind: String) { self.kind = kind }
    func perform() async throws -> some IntentResult {
        TapStore.add(kind)
        return .result()
    }
}

// MARK: - Pop-out

/// The theme's object rising out of a framed photo, like an accessory stuck on the Home Screen.
/// Tap it for the next photo; the wide one keeps the time.
struct PopOutWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdPopOut", intent: StickerIntent.self, provider: MinuteStickerProvider()) { e in
            Button(intent: TapIntent(kind: "popout")) {
                PopOutFace(theme: e.theme, photo: Calendar.current.component(.hour, from: e.date) + TapStore.count("popout"), date: e.date)
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Pop-out")
        .description("Your theme's object stepping out of a framed photo. Tap it for the next photo. Pick its spot to blend it into your wallpaper.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

// MARK: - Instant camera

/// An instant camera that prints a new photo from your theme every hour.
struct InstantCameraWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdInstantCamera", intent: StickerIntent.self, provider: HourStickerProvider()) { e in
            Button(intent: TapIntent(kind: "camera")) {
                InstantCameraFace(theme: e.theme, date: e.date, taps: TapStore.count("camera"))
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Instant camera")
        .description("A little camera that prints a new photo from your theme every hour. Tap it to snap the next one.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

// MARK: - Retro TV

struct RetroTVWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdRetroTV", intent: StickerIntent.self, provider: HourStickerProvider()) { e in
            Button(intent: TapIntent(kind: "tv")) {
                RetroTVFace(theme: e.theme, date: e.date, taps: TapStore.count("tv"))
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Retro TV")
        .description("An old TV that flips to a new photo from your theme every hour. Tap it to change the channel.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

// MARK: - Weather window

struct WeatherIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Weather window"
    static var description = IntentDescription("Type your city and pick the theme.")
    @Parameter(title: "City", default: "New York") var city: String
    @Parameter(title: "Celsius", default: false) var celsius: Bool
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Blend with wallpaper", default: .off) var spot: WidgetSpot
}

struct WeatherProvider: AppIntentTimelineProvider {
    struct Entry: TimelineEntry { let date: Date; let sticker: StickerProvider.Entry; let temp: Int?; let sky: Sky; let isDay: Bool; var days: [DayCast] = [] }
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, sticker: StickerProvider().placeholder(in: context), temp: 72, sky: .clear, isDay: true, days: DayCast.sample)
    }
    func snapshot(for c: WeatherIntent, in context: Context) async -> Entry {
        if context.isPreview { var e = entry(c, temp: 72, sky: .clear, isDay: true); e.days = DayCast.sample; return e }
        return await fetch(c)
    }
    func timeline(for c: WeatherIntent, in context: Context) async -> Timeline<Entry> {
        let e = await fetch(c)
        return Timeline(entries: [e], policy: .after(Date().addingTimeInterval(e.temp == nil ? 15 * 60 : 30 * 60)))
    }
    private func entry(_ c: WeatherIntent, temp: Int?, sky: Sky, isDay: Bool) -> Entry {
        let st = StickerProvider.Entry(date: .now, theme: c.theme?.theme ?? ThemeEntity.current, spot: c.spot, nudge: .zero)
        let hour = Calendar.current.component(.hour, from: .now)
        return Entry(date: .now, sticker: st, temp: temp, sky: sky, isDay: temp == nil ? (7..<19).contains(hour) : isDay)
    }

    /// Open-Meteo: free, no key. City name to place once (kept), then the current weather.
    private func fetch(_ c: WeatherIntent) async -> Entry {
        let city = c.city.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !city.isEmpty, let place = await locate(city) else { return entry(c, temp: nil, sky: .cloudy, isDay: true) }
        var q = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        q.queryItems = [
            .init(name: "latitude", value: String(format: "%.3f", place.0)),
            .init(name: "longitude", value: String(format: "%.3f", place.1)),
            .init(name: "current", value: "temperature_2m,weather_code,is_day"),
            .init(name: "temperature_unit", value: c.celsius ? "celsius" : "fahrenheit"),
            .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min"),
            .init(name: "forecast_days", value: "4"),
            .init(name: "timezone", value: "auto"),
        ]
        struct Now: Decodable { let temperature_2m: Double; let weather_code: Int; let is_day: Int }
        struct Daily: Decodable { let time: [String]; let weather_code: [Int]; let temperature_2m_max: [Double]; let temperature_2m_min: [Double] }
        struct Reply: Decodable { let current: Now; let daily: Daily? }
        guard let url = q.url, let got = try? await URLSession.shared.data(from: url),
              let r = try? JSONDecoder().decode(Reply.self, from: got.0) else { return entry(c, temp: nil, sky: .cloudy, isDay: true) }
        var e = entry(c, temp: Int(r.current.temperature_2m.rounded()), sky: Sky(code: r.current.weather_code), isDay: r.current.is_day == 1)
        if let d = r.daily {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
            let n = min(d.time.count, d.weather_code.count, d.temperature_2m_max.count, d.temperature_2m_min.count)
            e.days = (0..<n).compactMap { i in
                f.date(from: d.time[i]).map { DayCast(day: $0, sky: Sky(code: d.weather_code[i]),
                                                      hi: Int(d.temperature_2m_max[i].rounded()), lo: Int(d.temperature_2m_min[i].rounded())) }
            }
        }
        return e
    }

    private func locate(_ city: String) async -> (Double, Double)? {
        let key = "plugd.geo." + city.lowercased()
        if let v = UserDefaults.standard.array(forKey: key) as? [Double], v.count == 2 { return (v[0], v[1]) }
        var q = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        q.queryItems = [.init(name: "name", value: city), .init(name: "count", value: "1")]
        struct Place: Decodable { let latitude: Double; let longitude: Double }
        struct Reply: Decodable { let results: [Place]? }
        guard let url = q.url, let got = try? await URLSession.shared.data(from: url),
              let p = (try? JSONDecoder().decode(Reply.self, from: got.0))?.results?.first else { return nil }
        UserDefaults.standard.set([p.latitude, p.longitude], forKey: key)
        return (p.latitude, p.longitude)
    }
}

private struct WeatherWindowView: View {
    let entry: WeatherProvider.Entry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        if family == .systemMedium {
            WeatherWindowWideFace(theme: entry.sticker.theme, temp: entry.temp, sky: entry.sky, isDay: entry.isDay, days: entry.days, date: entry.date)
        } else {
            WeatherWindowFace(theme: entry.sticker.theme, temp: entry.temp, sky: entry.sky, isDay: entry.isDay, date: entry.date)
        }
    }
}

/// A window in your theme with the real weather outside it and the temperature on the sill.
struct WeatherWindowWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdWeatherWindow", intent: WeatherIntent.self, provider: WeatherProvider()) { e in
            WeatherWindowView(entry: e)
                .containerBackground(for: .widget) { StickerBackground(entry: e.sticker) }
        }
        .configurationDisplayName("Weather window")
        .description("Look out a window in your theme: rain, snow or sun as it is outside, and the temperature. The wide one adds the next days. Long-press to set your city.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

// MARK: - Checklist

/// Ticks live in the widget's own storage, keyed by the item's words. With "New every morning", a tick
/// only counts on the day it was made.
enum TodoStore {
    private static func key(_ item: String) -> String { "plugd.todo." + item.lowercased() }
    static func isDone(_ item: String, daily: Bool) -> Bool {
        guard let d = UserDefaults.standard.object(forKey: key(item)) as? Date else { return false }
        return !daily || Calendar.current.isDateInToday(d)
    }
    static func toggle(_ item: String, daily: Bool) {
        if isDone(item, daily: daily) { UserDefaults.standard.removeObject(forKey: key(item)) }
        else { UserDefaults.standard.set(Date(), forKey: key(item)) }
    }
}

struct ToggleTodoIntent: AppIntent {
    static var title: LocalizedStringResource = "Tick a to-do"
    static var isDiscoverable = false
    @Parameter(title: "Item") var item: String
    @Parameter(title: "Daily") var daily: Bool
    init() {}
    init(item: String, daily: Bool) { self.item = item; self.daily = daily }
    func perform() async throws -> some IntentResult {
        TodoStore.toggle(item, daily: daily)
        return .result()
    }
}

struct ChecklistIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Checklist"
    static var description = IntentDescription("Write up to five to-dos, one per line.")
    @Parameter(title: "To-dos (one per line)", default: "drink water\ngym\ntext mom\nhomework") var list: String
    @Parameter(title: "New every morning", default: true) var daily: Bool
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Blend with wallpaper", default: .off) var spot: WidgetSpot
}

struct ChecklistProvider: AppIntentTimelineProvider {
    struct Entry: TimelineEntry { let date: Date; let sticker: StickerProvider.Entry; let items: [String]; let done: Set<String>; let daily: Bool }
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, sticker: StickerProvider().placeholder(in: context), items: ["drink water", "gym", "text mom"], done: [], daily: true)
    }
    func snapshot(for c: ChecklistIntent, in context: Context) async -> Entry { entry(c) }
    func timeline(for c: ChecklistIntent, in context: Context) async -> Timeline<Entry> {
        let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400))
        return Timeline(entries: [entry(c)], policy: c.daily ? .after(midnight) : .never)
    }
    private func entry(_ c: ChecklistIntent) -> Entry {
        let items = c.list.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let st = StickerProvider.Entry(date: .now, theme: c.theme?.theme ?? ThemeEntity.current, spot: c.spot, nudge: .zero)
        return Entry(date: .now, sticker: st, items: Array(items.prefix(5)),
                     done: Set(items.filter { TodoStore.isDone($0, daily: c.daily) }), daily: c.daily)
    }
}

/// A spiral notepad in your theme with to-dos you tick right on the Home Screen.
struct ChecklistWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdChecklist", intent: ChecklistIntent.self, provider: ChecklistProvider()) { e in
            ChecklistFace(theme: e.sticker.theme, items: e.items, done: e.done) { item, view in
                Button(intent: ToggleTodoIntent(item: item, daily: e.daily)) { view }.buttonStyle(.plain)
            }
            .containerBackground(for: .widget) { StickerBackground(entry: e.sticker) }
        }
        .configurationDisplayName("Checklist")
        .description("A notepad in your theme. Tap a to-do to tick it. Long-press to write your list.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

// MARK: - Habit jar

/// Today's count for a habit, kept in the widget's own storage and starting over each morning.
enum HabitStore {
    private static func key(_ name: String) -> String { "plugd.habit." + name.lowercased() }
    static func count(_ name: String) -> Int {
        guard let d = UserDefaults.standard.dictionary(forKey: key(name)),
              let day = d["day"] as? Date, Calendar.current.isDateInToday(day) else { return 0 }
        return d["n"] as? Int ?? 0
    }
    static func set(_ name: String, _ n: Int) {
        UserDefaults.standard.set(["day": Date(), "n": n], forKey: key(name))
    }
}

struct AddHabitIntent: AppIntent {
    static var title: LocalizedStringResource = "Add one"
    static var isDiscoverable = false
    @Parameter(title: "Habit") var name: String
    @Parameter(title: "Goal") var goal: Int
    init() {}
    init(name: String, goal: Int) { self.name = name; self.goal = goal }
    func perform() async throws -> some IntentResult {
        let n = HabitStore.count(name)
        HabitStore.set(name, n >= goal ? 0 : n + 1)
        return .result()
    }
}

struct HabitIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Habit jar"
    static var description = IntentDescription("Name the habit and set a daily goal.")
    @Parameter(title: "Habit", default: "water") var name: String
    @Parameter(title: "Daily goal", default: 8, controlStyle: .stepper, inclusiveRange: (1, 20)) var goal: Int
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Blend with wallpaper", default: .off) var spot: WidgetSpot
}

struct HabitProvider: AppIntentTimelineProvider {
    struct Entry: TimelineEntry { let date: Date; let sticker: StickerProvider.Entry; let name: String; let goal: Int; let count: Int }
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, sticker: StickerProvider().placeholder(in: context), name: "water", goal: 8, count: 3)
    }
    func snapshot(for c: HabitIntent, in context: Context) async -> Entry { entry(c, preview: context.isPreview) }
    func timeline(for c: HabitIntent, in context: Context) async -> Timeline<Entry> {
        let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400))
        return Timeline(entries: [entry(c, preview: false)], policy: .after(midnight))
    }
    private func entry(_ c: HabitIntent, preview: Bool) -> Entry {
        let st = StickerProvider.Entry(date: .now, theme: c.theme?.theme ?? ThemeEntity.current, spot: c.spot, nudge: .zero)
        let name = c.name.trimmingCharacters(in: .whitespaces).isEmpty ? "water" : c.name
        return Entry(date: .now, sticker: st, name: name, goal: max(1, c.goal), count: preview ? 3 : HabitStore.count(name))
    }
}

/// The theme's glass jar, filling a little each time you tap it. Water glasses, pages read, anything daily.
struct HabitJarWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdHabitJar", intent: HabitIntent.self, provider: HabitProvider()) { e in
            let water = e.name.lowercased().contains("water")
            Button(intent: AddHabitIntent(name: e.name, goal: e.goal)) {
                PowerJarFace(theme: e.sticker.theme, level: Double(e.count) / Double(e.goal),
                             label: "\(e.count)/\(e.goal)", symbol: e.count >= e.goal ? "checkmark" : (water ? "drop.fill" : "plus"))
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { StickerBackground(entry: e.sticker) }
        }
        .configurationDisplayName("Habit jar")
        .description("Tap the jar each time you drink water (or any daily habit). It fills up and starts over every morning.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

// MARK: - Snow globe

/// How many times the globe has been shaken, and when last, in the widget's own storage.
enum GlobeStore {
    static var shakes: Int { UserDefaults.standard.integer(forKey: "plugd.globe.shakes") }
    static var last: Date { UserDefaults.standard.object(forKey: "plugd.globe.at") as? Date ?? .distantPast }
    static func shake() {
        UserDefaults.standard.set(shakes + 1, forKey: "plugd.globe.shakes")
        UserDefaults.standard.set(Date(), forKey: "plugd.globe.at")
    }
}

struct ShakeGlobeIntent: AppIntent {
    static var title: LocalizedStringResource = "Shake the snow globe"
    static var isDiscoverable = false
    init() {}
    func perform() async throws -> some IntentResult {
        GlobeStore.shake()
        return .result()
    }
}

struct GlobeProvider: AppIntentTimelineProvider {
    struct Entry: TimelineEntry { let date: Date; let sticker: StickerProvider.Entry; let shakes: Int; let swirl: Bool }
    private let base = StickerProvider()
    func placeholder(in context: Context) -> Entry { Entry(date: .now, sticker: base.placeholder(in: context), shakes: 0, swirl: false) }
    func snapshot(for c: StickerIntent, in context: Context) async -> Entry {
        Entry(date: .now, sticker: base.entry(c), shakes: GlobeStore.shakes, swirl: false)
    }
    func timeline(for c: StickerIntent, in context: Context) async -> Timeline<Entry> {
        let now = Date(), n = GlobeStore.shakes
        let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
        // Just shaken: snow up now, settled a few seconds later.
        if now.timeIntervalSince(GlobeStore.last) < 10 {
            let up = Entry(date: now, sticker: base.entry(c, at: now), shakes: n, swirl: true)
            let down = Entry(date: now.addingTimeInterval(4), sticker: base.entry(c, at: now.addingTimeInterval(4)), shakes: n, swirl: false)
            return Timeline(entries: [up, down], policy: .after(midnight))
        }
        return Timeline(entries: [Entry(date: now, sticker: base.entry(c, at: now), shakes: n, swirl: false)], policy: .after(midnight))
    }
}

/// A snow globe with your theme inside. Tap it to shake: the snow flies up and the scene changes.
struct SnowGlobeWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdSnowGlobe", intent: StickerIntent.self, provider: GlobeProvider()) { e in
            Button(intent: ShakeGlobeIntent()) {
                SnowGlobeFace(theme: e.sticker.theme, shakes: e.shakes, swirl: e.swirl, date: e.date)
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { StickerBackground(entry: e.sticker) }
        }
        .configurationDisplayName("Snow globe")
        .description("A glass snow globe with your theme inside. Tap it to shake the snow, and see a new scene.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

// MARK: - Shelf wall

/// Two floating shelves with a TV, a snow globe and a record player in your theme. Tap to change the channel.
struct ShelfWallWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdShelfWall", intent: StickerIntent.self, provider: HourStickerProvider()) { e in
            Button(intent: TapIntent(kind: "tv")) {
                ShelfWallFace(theme: e.theme, date: e.date, taps: TapStore.count("tv"))
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Shelf wall")
        .description("Two shelves with a TV, a snow globe and a record player in your theme. Tap to change the channel.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

/// A neon tube clock on the theme's own wall. Tap to change the tube colour.
struct NeonSignWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdNeonSign", intent: StickerIntent.self, provider: MinuteStickerProvider()) { e in
            Button(intent: TapIntent(kind: "neon")) {
                NeonSignFace(theme: e.theme, date: e.date, taps: TapStore.count("neon"))
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { Color.black }
        }
        .configurationDisplayName("Neon sign")
        .description("A glowing neon clock hung on a brick or concrete wall in your theme. Tap it to change the colour.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

/// New wax positions every five minutes, so the lamp keeps flowing on the Home Screen.
struct LavaProvider: AppIntentTimelineProvider {
    typealias Entry = StickerProvider.Entry
    private let base = StickerProvider()
    func placeholder(in context: Context) -> Entry { base.placeholder(in: context) }
    func snapshot(for c: StickerIntent, in context: Context) async -> Entry { base.entry(c) }
    func timeline(for c: StickerIntent, in context: Context) async -> Timeline<Entry> {
        let entries = (0..<24).map { base.entry(c, at: Date.now.addingTimeInterval(Double($0) * 300)) }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

/// A lava lamp in your theme's metal with real flowing wax. Tap to change the colours.
struct LavaLampWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdLavaLamp", intent: StickerIntent.self, provider: LavaProvider()) { e in
            Button(intent: TapIntent(kind: "lava")) {
                LavaLampFace(theme: e.theme, date: e.date, taps: TapStore.count("lava"))
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Lava lamp")
        .description("A lava lamp with wax that keeps flowing. Tap it to change the colours.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

/// Battery as a candle that burns down as the battery runs low, in your theme's holder.
struct CandleWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdCandle", intent: ThemeWidgetIntent.self, provider: PlugdProvider()) { e in
            CandleFace(theme: e.theme, level: e.level, charging: e.charging, date: e.date)
                .containerBackground(for: .widget) {
                    if let wp = e.theme.wallPhoto(0) {
                        Image(uiImage: wp).resizable().scaledToFill().blur(radius: 10).overlay(Color.black.opacity(0.45))
                    } else { e.theme.c0 }
                }
                .widgetURL(URL(string: "plugd://charge"))
        }
        .configurationDisplayName("Candle battery")
        .description("Your battery as a candle that burns down as it runs low and burns bright while charging.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

enum PlantStore {
    private static let d = UserDefaults.standard
    static func day(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }
    static var total: Int { d.integer(forKey: "plugd.plant.total") }
    static var lastDate: Date? {
        let v = d.double(forKey: "plugd.plant.lastAt")
        return v > 0 ? Date(timeIntervalSince1970: v) : nil
    }
    static func wateredToday(_ now: Date) -> Bool { lastDate.map { day($0) == day(now) } ?? false }
    static func daysDry(_ now: Date) -> Int {
        guard let l = lastDate else { return 0 }
        let cal = Calendar.current
        return max(0, cal.dateComponents([.day], from: cal.startOfDay(for: l), to: cal.startOfDay(for: now)).day ?? 0)
    }
    /// Grows one stage per two waterings; a plant left a week dry loses a stage.
    static func stage(_ now: Date) -> Int {
        let s = min(4, total / 2)
        return daysDry(now) >= 7 ? max(0, s - 1) : s
    }
    static func water() {
        guard !wateredToday(.now) else { return }
        d.set(total + 1, forKey: "plugd.plant.total")
        d.set(Date.now.timeIntervalSince1970, forKey: "plugd.plant.lastAt")
    }
}

struct WaterPlantIntent: AppIntent {
    static var title: LocalizedStringResource = "Water the plant"
    static var isDiscoverable = false
    func perform() async throws -> some IntentResult {
        PlantStore.water()
        return .result()
    }
}

/// A potted plant in your theme's glaze. Tap once a day to water it and watch it grow.
struct PlantWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdPlant", intent: StickerIntent.self, provider: DayStickerProvider()) { e in
            Button(intent: WaterPlantIntent()) {
                PlantFace(theme: e.theme, stage: PlantStore.stage(e.date), daysDry: PlantStore.daysDry(e.date),
                          wateredToday: PlantStore.wateredToday(e.date))
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Plant")
        .description("A little plant in your theme's pot. Tap it once a day to water it, and it grows every couple of days.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

enum FishStore {
    static let key = "plugd.fish.fedAt"
    static var fedAt: Date? {
        let v = UserDefaults.standard.double(forKey: key)
        return v > 0 ? Date(timeIntervalSince1970: v) : nil
    }
}

struct FeedFishIntent: AppIntent {
    static var title: LocalizedStringResource = "Feed the fish"
    static var isDiscoverable = false
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(Date.now.timeIntervalSince1970, forKey: FishStore.key)
        return .result()
    }
}

/// A fish tank in your theme's trim with fish that keep swimming. Tap to feed them.
struct FishTankWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdFishTank", intent: StickerIntent.self, provider: LavaProvider()) { e in
            Button(intent: FeedFishIntent()) {
                FishTankFace(theme: e.theme, date: e.date, fedAt: FishStore.fedAt)
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Fish tank")
        .description("A little tank with fish that swim all day. Tap it to feed them.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

enum AdventStore {
    static func key(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return "plugd.advent.\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }
    static func opened(_ d: Date) -> Bool { UserDefaults.standard.bool(forKey: key(d)) }
}

struct OpenAdventDoorIntent: AppIntent {
    static var title: LocalizedStringResource = "Open today's door"
    static var isDiscoverable = false
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(true, forKey: AdventStore.key(.now))
        return .result()
    }
}

/// A picture advent calendar in your theme. Tap to open today's door.
struct AdventWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdAdvent", intent: StickerIntent.self, provider: DayStickerProvider()) { e in
            Button(intent: OpenAdventDoorIntent()) {
                AdventFace(theme: e.theme, date: e.date, openedToday: AdventStore.opened(e.date))
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Advent calendar")
        .description("A picture advent calendar with a photo behind every door. Tap it each day in December to open that day's door.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

/// A retro handheld playing your theme as pixel art. Hearts show battery. Tap for the next level.
struct HandheldWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdHandheld", intent: StickerIntent.self, provider: HourStickerProvider()) { e in
            HandheldWidgetView(entry: e)
                .containerBackground(for: .widget) { StickerBackground(entry: e) }
        }
        .configurationDisplayName("Handheld")
        .description("A retro handheld playing your theme as pixel art. The hearts are your battery. Tap it for the next level.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

private struct HandheldWidgetView: View {
    let entry: StickerProvider.Entry
    var body: some View {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let raw = UIDevice.current.batteryLevel
        return Button(intent: TapIntent(kind: "handheld")) {
            HandheldFace(theme: entry.theme, date: entry.date, taps: TapStore.count("handheld"), level: raw >= 0 ? Double(raw) : nil)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Sticky note

struct NoteIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Sticky note"
    static var description = IntentDescription("Write your note and pick the theme.")
    @Parameter(title: "Note", default: "drink water\nyou got this") var note: String
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Blend with wallpaper", default: .off) var spot: WidgetSpot
}

struct NoteProvider: AppIntentTimelineProvider {
    struct Entry: TimelineEntry { let date: Date; let sticker: StickerProvider.Entry; let text: String }
    func placeholder(in context: Context) -> Entry { Entry(date: .now, sticker: StickerProvider().placeholder(in: context), text: "") }
    func snapshot(for c: NoteIntent, in context: Context) async -> Entry { entry(c) }
    func timeline(for c: NoteIntent, in context: Context) async -> Timeline<Entry> { Timeline(entries: [entry(c)], policy: .never) }
    func entry(_ c: NoteIntent) -> Entry {
        let st = StickerProvider.Entry(date: .now, theme: c.theme?.theme ?? ThemeEntity.current, spot: c.spot, nudge: .zero)
        return Entry(date: .now, sticker: st, text: c.note)
    }
}

/// A sticky note in your theme's colour with your own words on it.
struct StickyNoteWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PlugdStickyNote", intent: NoteIntent.self, provider: NoteProvider()) { e in
            StickyNoteFace(theme: e.sticker.theme, text: e.text)
                .containerBackground(for: .widget) { StickerBackground(entry: e.sticker) }
        }
        .configurationDisplayName("Sticky note")
        .description("A sticky note in your theme with your own words. Long-press the widget to write on it.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}
