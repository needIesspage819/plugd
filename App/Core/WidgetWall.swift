import SwiftUI
import WidgetKit

/// CI snapshot of every Home Screen widget face at real iPhone 17 Pro point sizes, on the theme's wallpaper,
/// a page at a time: `-snapshot widget-wall-1`, `widget-wall-2`, ... and `widget-wall-lock` for the Lock Screen faces.
/// Each cell copies its widget: same face, same container background, same content margins, 22 pt corners.
struct WidgetWall: View {
    let theme: PlugdTheme
    let page: Int

    static let small = CGSize(width: 170, height: 170)
    static let medium = CGSize(width: 364, height: 170)
    static let large = CGSize(width: 364, height: 382)
    static let labelHeight: CGFloat = 15
    static let rowGap: CGFloat = 6
    /// Room under the status bar down to the home indicator.
    static let budget: CGFloat = 806

    /// "widget-wall-3" is page 3, "widget-wall" page 1, "widget-wall-lock" the Lock Screen page (0).
    static func page(_ screen: String?) -> Int {
        guard let last = screen?.split(separator: "-").last else { return 1 }
        if last == "lock" { return 0 }
        return Int(String(last)) ?? 1
    }

    struct Item {
        let name: String
        let size: CGSize
        let margins: Bool
        let content: AnyView
        let background: AnyView
    }

    var body: some View {
        ZStack(alignment: .top) {
            ThemeArt(theme: theme)
            if page == 0 {
                LockWall(theme: theme)
            } else {
                let pages = Self.pages(items)
                let rows = pages[max(0, min(page, pages.count) - 1)]
                VStack(spacing: Self.rowGap) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: 24) {
                            ForEach(Array(row.enumerated()), id: \.offset) { _, item in
                                WallCell(item: item)
                            }
                        }
                    }
                }
                .padding(.top, 56)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
    }

    /// Two smalls share a row; mediums and larges get their own. Rows fill pages top to bottom.
    static func pages(_ items: [Item]) -> [[[Item]]] {
        var rows: [[Item]] = []
        var waiting: Item? = nil
        for it in items {
            if it.size == small {
                if let w = waiting { rows.append([w, it]); waiting = nil } else { waiting = it }
            } else {
                if let w = waiting { rows.append([w]); waiting = nil }
                rows.append([it])
            }
        }
        if let w = waiting { rows.append([w]) }
        var pages: [[[Item]]] = []
        var current: [[Item]] = []
        var used: CGFloat = 0
        for r in rows {
            let h = (r.first?.size.height ?? 0) + labelHeight
            if !current.isEmpty, used + rowGap + h > budget {
                pages.append(current); current = []; used = 0
            }
            used += current.isEmpty ? h : rowGap + h
            current.append(r)
        }
        if !current.isEmpty { pages.append(current) }
        return pages.isEmpty ? [[]] : pages
    }

    /// Days to the next Christmas (the countdown's default), and that day.
    static func christmas(from now: Date) -> (Int, Date) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let year = cal.component(.year, from: today)
        var target = cal.date(from: DateComponents(year: year, month: 12, day: 25)) ?? today
        if target < today { target = cal.date(from: DateComponents(year: year + 1, month: 12, day: 25)) ?? today }
        return (max(0, cal.dateComponents([.day], from: today, to: target).day ?? 0), target)
    }

    private func item<C: View, B: View>(_ name: String, _ size: CGSize, margins: Bool = false, _ content: C, _ bg: B) -> Item {
        Item(name: name, size: size, margins: margins, content: AnyView(content), background: AnyView(bg))
    }

    /// The see-through sticker widgets with no spot picked: a soft wash of the theme colour.
    private var wash: some View { theme.c0.opacity(0.35) }

    @ViewBuilder
    private func blurred(_ img: UIImage?, _ radius: CGFloat, _ dim: Double) -> some View {
        if let img {
            Image(uiImage: img).resizable().scaledToFill().blur(radius: radius).overlay(Color.black.opacity(dim))
        } else {
            theme.c0
        }
    }

    @ViewBuilder
    private var artBackground: some View {
        if let img = theme.widgetPhoto(Calendar.current.component(.hour, from: Date())) {
            PhotoArt(image: img, theme: theme, variant: 0)
        } else {
            ThemeArt(theme: theme, variant: 2)
        }
    }

    @ViewBuilder
    private var countdownBackground: some View {
        if let img = theme.widgetPhoto(2) {
            Image(uiImage: img).resizable().scaledToFill()
                .overlay(LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom))
        } else {
            theme.c0
        }
    }

    @ViewBuilder
    private var tileBackground: some View {
        if let img = Cutouts.image(theme, 2) {
            Image(uiImage: img).resizable().interpolation(.high).scaledToFill()
        } else {
            ThemeArt(theme: theme, variant: 2)
        }
    }

    private func art(_ t: PlugdTheme, _ d: Date, _ size: WidgetFamily) -> some View {
        ZStack {
            LiveAmbient(theme: t)
            ArtFace(theme: t, date: d, size: size).padding()
        }
    }

    private func sticker(_ size: WidgetFamily) -> some View {
        ZStack {
            LiveAmbient(theme: theme, strength: 0.85)
            StickerSpread(theme: theme, pop: false, size: size)
        }
    }

    private var items: [Item] {
        let t = theme, d = Date(), S = Self.small, M = Self.medium, L = Self.large
        let hour = Calendar.current.component(.hour, from: d)
        let (days, target) = Self.christmas(from: d)
        let label = CountdownLockFace.label(days, "Christmas")
        var a: [Item] = []
        // Small
        a.append(item("Battery", S, margins: true, BatterySmallFace(theme: t, level: 0.64, charging: true), t.c0))
        a.append(item("Date", S, margins: true, DateFace(theme: t, date: d), t.c0))
        a.append(item("Theme art", S, art(t, d, .systemSmall), artBackground))
        a.append(item("Sticker", S, sticker(.systemSmall), wash))
        a.append(item("Power object", S, margins: true, ObjectBatteryFace(theme: t, level: 0.64, charging: true), blurred(t.wallPhoto(0), 12, 0.35)))
        a.append(item("Photo pile", S, PhotoStackFace(theme: t, date: d, size: .systemSmall), blurred(t.wallPhoto(0), 14, 0.35)))
        a.append(item("Clock", S, ClockFace(theme: t, date: d, size: .systemSmall), blurred(t.widgetPhoto(1), 10, 0.4)))
        a.append(item("Countdown", S, CountdownBig(theme: t, days: days, label: label, object: false, target: target), countdownBackground))
        a.append(item("Desk calendar", S, DatePadFace(theme: t, date: d), wash))
        a.append(item("Alarm clock", S, AlarmClockFace(theme: t, date: d), wash))
        a.append(item("Power jar", S, PowerJarFace(theme: t, level: 0.64, charging: true), blurred(t.wallPhoto(0), 12, 0.35)))
        a.append(item("Instant camera", S, InstantCameraFace(theme: t, date: d), wash))
        a.append(item("Pop-out", S, PopOutFace(theme: t, photo: hour, date: d), wash))
        a.append(item("Sticky note", S, StickyNoteFace(theme: t), wash))
        a.append(item("Retro TV", S, RetroTVFace(theme: t, date: d), wash))
        a.append(item("Weather window", S, WeatherWindowFace(theme: t, date: d), wash))
        a.append(item("Checklist", S, ChecklistFace(theme: t), wash))
        a.append(item("Habit jar", S, PowerJarFace(theme: t, level: 3.0 / 8.0, label: "3/8", symbol: "drop.fill"), wash))
        a.append(item("Snow globe", S, SnowGlobeFace(theme: t, date: d), wash))
        a.append(item("Lava lamp", S, LavaLampFace(theme: t, date: d), wash))
        a.append(item("Handheld", S, HandheldFace(theme: t, date: d, level: 0.64), wash))
        a.append(item("Fish tank", S, FishTankFace(theme: t, date: d), wash))
        a.append(item("Candle battery", S, CandleFace(theme: t, level: 0.64, date: d), blurred(t.wallPhoto(0), 10, 0.45)))
        a.append(item("Plant", S, PlantFace(theme: t), wash))
        // Medium
        a.append(item("Battery", M, margins: true, BatteryMediumFace(theme: t, level: 0.64, charging: true), t.c0))
        a.append(item("Theme art", M, art(t, d, .systemMedium), artBackground))
        a.append(item("Sticker", M, sticker(.systemMedium), wash))
        a.append(item("Art tile", M, Color.clear, tileBackground))
        a.append(item("Photo pile", M, PhotoStackFace(theme: t, date: d, size: .systemMedium), blurred(t.wallPhoto(0), 14, 0.35)))
        a.append(item("Clock", M, ClockFace(theme: t, date: d, size: .systemMedium), blurred(t.widgetPhoto(1), 10, 0.4)))
        a.append(item("Countdown", M, CountdownBig(theme: t, days: days, label: label, object: true, target: target), countdownBackground))
        a.append(item("Shelf", M, ShelfFace(theme: t), wash))
        a.append(item("Photo garland", M, GarlandFace(theme: t), wash))
        a.append(item("Record player", M, RecordPlayerFace(theme: t), wash))
        a.append(item("Pop-out", M, PopOutFace(theme: t, photo: hour, date: d), wash))
        a.append(item("Weather window", M, WeatherWindowWideFace(theme: t, date: d), wash))
        a.append(item("Neon sign", M, NeonSignFace(theme: t, date: d), Color.black))
        a.append(item("Advent calendar", M, AdventFace(theme: t, date: d), Color.clear))
        // Large
        a.append(item("Theme art", L, art(t, d, .systemLarge), artBackground))
        a.append(item("Sticker", L, sticker(.systemLarge), wash))
        a.append(item("Power object", L, margins: true, ObjectBatteryFace(theme: t, level: 0.64, charging: true), blurred(t.wallPhoto(0), 12, 0.35)))
        a.append(item("Photo pile", L, PhotoStackFace(theme: t, date: d, size: .systemLarge), blurred(t.wallPhoto(0), 14, 0.35)))
        a.append(item("Cork board", L, CorkBoardFace(theme: t), wash))
        a.append(item("Pop-out", L, PopOutFace(theme: t, photo: hour, date: d), wash))
        a.append(item("Shelf wall", L, ShelfWallFace(theme: t, date: d), wash))
        return a
    }
}

/// One widget at its true size: container background behind, the face inside the system's 16 pt margins
/// when the widget keeps them, clipped to the Home Screen's 22 pt continuous corners. Name underneath.
private struct WallCell: View {
    let item: WidgetWall.Item
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let pad: CGFloat = item.margins ? 16 : 0
        VStack(spacing: 3) {
            item.content
                .padding(pad)
                .frame(width: item.size.width, height: item.size.height)
                .background { item.background }
                .clipShape(shape)
            Text(item.name)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.9), radius: 2)
                .lineLimit(1)
                .frame(height: WidgetWall.labelHeight - 3)
        }
    }
}

/// Lock Screen faces at their true sizes on the dimmed wallpaper, with a faint outline of each widget's bounds.
private struct LockWall: View {
    let theme: PlugdTheme
    var body: some View {
        let d = Date()
        let xmas = WidgetWall.christmas(from: d)
        let days = xmas.0, target = xmas.1
        VStack(spacing: 22) {
            HStack(spacing: 18) {
                slot("Battery", 72, 72, 36) { BatteryLockFace(level: 0.64, charging: true, family: .accessoryCircular) }
                slot("Clock", 72, 72, 36) { LockClockFace(date: d) }
                slot("Battery off charge", 72, 72, 36) { BatteryLockFace(level: 0.31, charging: false, family: .accessoryCircular) }
            }
            HStack(spacing: 18) {
                slot("Battery", 172, 76, 12) { BatteryLockFace(level: 0.64, charging: true, family: .accessoryRectangular) }
                slot("Countdown", 172, 76, 12) { CountdownLockFace(title: "Christmas", days: days, target: target) }
            }
            HStack(spacing: 18) {
                slot("Countdown, day before", 172, 76, 12) {
                    CountdownLockFace(title: "Christmas", days: 1, target: d.addingTimeInterval(9 * 3600))
                }
                slot("Countdown, the day", 172, 76, 12) { CountdownLockFace(title: "Christmas", days: 0, target: d) }
            }
            slot("Battery inline", 240, 22, 6) { BatteryLockFace(level: 0.64, charging: true, family: .accessoryInline) }
            slot("Countdown inline", 240, 22, 6) { CountdownLockFace(title: "Christmas", days: days, target: target, inline: true) }
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .padding(.top, 110)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background { Color.black.opacity(0.62) }
    }

    private func slot<C: View>(_ name: String, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, @ViewBuilder _ face: () -> C) -> some View {
        VStack(spacing: 4) {
            face()
                .frame(width: w, height: h)
                .overlay(RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            Text(name).font(.system(size: 10, weight: .semibold)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
        }
    }
}
