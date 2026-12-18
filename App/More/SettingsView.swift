import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var guide: AutomationGuide.Kind?
    @State private var confirmReset = false

    var body: some View {
        let t = app.theme
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image("PlugdLogo").resizable().frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Plugd").font(.title3.weight(.bold))
                            Text("Version \(version)").font(.subheadline).foregroundStyle(.secondary)
                            if let d = ProvisionInfo.expiry {
                                Text("Signed until \(d.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Widgets") {
                    WidgetGallery(theme: t)
                        .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))
                    Text("Long-press your Home Screen › Edit › Add Widget › Plugd. Pick a theme in each widget's settings. For a floating Sticker: set the theme's wallpaper, then in the Sticker's settings pick its spot under Blend with wallpaper (nudge if the edge shows).")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Automations") {
                    row("Open Plugd on plug-in", "bolt.badge.automatic") { guide = .charging }
                    row("Charging wallpaper", "photo.on.rectangle.angled") { guide = .wallpaper }
                    row("Change theme on a schedule", "calendar.badge.clock") { guide = .theme }
                    row("New wallpaper every day", "shuffle") { guide = .shuffle }
                }

                Section("Feel") {
                    Toggle("Haptics", isOn: $app.haptics)
                    Toggle("Charging screen when opened on charger", isOn: $app.autoChargeScreen)
                    Toggle("Keep screen on while charging", isOn: $app.keepAwake)
                    Toggle("Show seconds", isOn: $app.showSeconds)
                }

                Section("Alerts") {
                    Toggle("Charged to 100%", isOn: $app.notifyFull)
                    Toggle("Charged to 80%", isOn: $app.notify80)
                    Button("Remind me before signing runs out") { scheduleExpiryReminder() }
                }

                Section("Help") {
                    DisclosureGroup("Icons don't change?") {
                        Text("iOS can't swap real app icons. Plugd makes themed shortcuts that open your apps. Install the pack, then move the real apps to the App Library.").font(.footnote)
                    }
                    DisclosureGroup("A shortcut icon opens Shortcuts first?") {
                        Text("Plugd icons use web clips, which open apps straight away. If one doesn't, check its link in Icons › hold the app › Edit.").font(.footnote)
                    }
                    DisclosureGroup("App stops opening after 7 days") {
                        Text("Free Apple IDs sign apps for 7 days. Plug into your PC and press Start in Sideloadly again. Your themes stay.").font(.footnote)
                    }
                }

                Section("Credits") {
                    NavigationLink("Photo credits (\(StockArt.credits.count))") { PhotoCreditsView() }
                    DisclosureGroup("Art and licenses") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Theme photos are from Wikimedia Commons under free licenses (CC0, CC BY, CC BY-SA). Each photographer is listed in Photo credits.")
                            Text("Some hero wallpapers are AI-made for Plugd. 3D icon art is Microsoft Fluent Emoji (MIT).")
                            Text("Open-source palettes (MIT): Dracula, Nord, Catppuccin, gruvbox, Tokyo Night, Rosé Pine, Solarized, Everforest, Kanagawa, SynthWave '84, Atom One Dark, Night Owl.")
                            Text("App names belong to their owners.")
                        }
                        .font(.footnote)
                    }
                }

                Section {
                    Button("Show welcome again") { app.onboarded = false; dismiss() }
                    Button("Reset all settings", role: .destructive) { confirmReset = true }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ScreenBackground(theme: t))
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: Binding(get: { guide.map(GuideBox.init) }, set: { guide = $0?.kind })) { box in
                AutomationGuide(kind: box.kind).environmentObject(app)
            }
            .confirmationDialog("Reset Plugd?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset", role: .destructive) { reset() }
            } message: { Text("Your own themes and icon picks are kept.") }
        }
        .tint(t.accent)
    }

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }

    private func row(_ title: String, _ symbol: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            HStack {
                Label(title, systemImage: symbol).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
    }

    private func reset() {
        app.autoChargeScreen = true; app.liveActivity = true; app.notifyFull = true; app.notify80 = false
        app.keepAwake = true; app.haptics = true; app.showSeconds = false; app.liveCharging = true
        app.themeID = ThemeLibrary.fallback.id
        app.flash("Settings reset")
    }

    private func scheduleExpiryReminder() {
        guard let exp = ProvisionInfo.expiry else { app.flash("No signing date found"); return }
        let when = exp.addingTimeInterval(-24 * 3600)
        guard when > Date() else { app.flash("Signing ends within a day"); return }
        Task {
            let center = UNUserNotificationCenter.current()
            let ok = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard ok else { app.flash("Turn on notifications for Plugd"); return }
            let content = UNMutableNotificationContent()
            content.title = "Plugd runs out tomorrow"
            content.body = "Plug into your PC and re-sign it in Sideloadly."
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: when)
            let req = UNNotificationRequest(identifier: "plugd.expiry", content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            try? await center.add(req)
            app.flash("Reminder set for \(when.formatted(date: .abbreviated, time: .shortened))")
        }
    }
}

private struct GuideBox: Identifiable {
    let kind: AutomationGuide.Kind
    var id: String { "\(kind)" }
}

/// Previews of every Plugd widget in the current theme.
struct WidgetGallery: View {
    let theme: PlugdTheme
    var body: some View {
        let state = ChargeMath.state(level: 0.64, rate: 0.011, charging: true)
        ScrollView(.horizontal, showsIndicators: false) {
            // Lazy: ~35 faces with photos and cutouts all drawn at once is a big memory spike.
            LazyHStack(spacing: 14) {
                tile("Battery", 158) { BatterySmallFace(theme: theme, level: 0.64, charging: true, fullText: "Full in 34 min") }
                tile("Battery wide", 338) { BatteryMediumFace(theme: theme, level: 0.64, charging: true, fullText: "Full in 34 min") }
                tile("Date", 158) { DateFace(theme: theme, date: Date()) }
                tile("Desk calendar", 158, photo: 1) { DatePadFace(theme: theme, date: Date()).padding(-14) }
                tile("Alarm clock", 158, photo: 2) { AlarmClockFace(theme: theme, date: Date()).padding(-14) }
                tile("Clock", 158, photo: 1) { ClockFace(theme: theme, date: Date()) }
                tile("Countdown", 338, photo: 2) {
                    CountdownBig(theme: theme, days: daysToChristmas, label: daysToChristmas == 0 ? "Christmas is today" : "days until Christmas", object: true).padding(-16)
                }
                tile("Photo pile", 158, photo: 0) { PhotoStackFace(theme: theme, date: Date()) }
                tile("Art", 158, art: true) { ArtFace(theme: theme, date: Date()) }
                tile("Sticker", 158) { StickerFace(theme: theme) }
                if Cutouts.image(theme, 3) != nil { tile("Second look", 158) { StickerFace(theme: theme, variant: 3) } }
                if Cutouts.image(theme, 7) != nil { tile("Cork board", 158) { CorkBoardFace(theme: theme).padding(-14) } }
                if Cutouts.image(theme, 8) != nil { tile("Photo garland", 338) { GarlandFace(theme: theme) } }
                if Cutouts.image(theme, 9) != nil { tile("Record player", 338) { RecordPlayerFace(theme: theme) } }
                if Cutouts.image(theme, 10) != nil { tile("Power jar", 158) { PowerJarFace(theme: theme, level: 0.64, charging: true) } }
                if Cutouts.image(theme, 12) != nil { tile("Instant camera", 158) { InstantCameraFace(theme: theme) } }
                if Cutouts.image(theme, 13) != nil { tile("Sticky note", 158) { StickyNoteFace(theme: theme) } }
                if Cutouts.image(theme, 14) != nil { tile("Retro TV", 158) { RetroTVFace(theme: theme) } }
                if Cutouts.image(theme, 17) != nil { tile("Weather window", 158) { WeatherWindowFace(theme: theme, temp: 34, sky: .snow) } }
                if Cutouts.image(theme, 17) != nil { tile("Weather wide", 338) { WeatherWindowWideFace(theme: theme, temp: 34, sky: .snow) } }
                if Cutouts.image(theme, 20) != nil { tile("Checklist", 158) { ChecklistFace(theme: theme) } }
                if Cutouts.image(theme, 21) != nil { tile("Snow globe", 158) { SnowGlobeFace(theme: theme) } }
                if Cutouts.image(theme, 24) != nil { tile("Shelf wall", 338, height: 354) { ShelfWallFace(theme: theme).padding(-16) } }
                if Cutouts.image(theme, 25) != nil { tile("Neon sign", 338) { NeonSignFace(theme: theme).padding(-16) } }
                if Cutouts.image(theme, 26) != nil { tile("Lava lamp", 158) { LavaLampFace(theme: theme) } }
                if Cutouts.image(theme, 29) != nil { tile("Advent calendar", 338) { AdventFace(theme: theme).padding(-16) } }
                if Cutouts.image(theme, 30) != nil { tile("Handheld", 158) { HandheldFace(theme: theme, level: 0.6) } }
                if Cutouts.image(theme, 33) != nil { tile("Fish tank", 158) { FishTankFace(theme: theme) } }
                if Cutouts.image(theme, 36) != nil { tile("Candle battery", 158) { CandleFace(theme: theme, level: 0.64, charging: true) } }
                if Cutouts.image(theme, 38) != nil { tile("Plant", 158) { PlantFace(theme: theme, stage: 4, wateredToday: true) } }
                if Cutouts.image(theme, 10) != nil { tile("Habit jar", 158) { PowerJarFace(theme: theme, level: 3.0 / 8, label: "3/8", symbol: "drop.fill") } }
                if Cutouts.image(theme, 4) != nil || Cutouts.image(theme, 3) != nil { tile("Shelf", 338) { ShelfFace(theme: theme) } }
                if Cutouts.image(theme, 1) != nil { tile("Power Object", 158) { ObjectBatteryFace(theme: theme, level: 0.64, charging: true) } }
                if let img = Cutouts.image(theme, 2) {
                    tile("Art tile", 338) { Image(uiImage: img).resizable().scaledToFill().padding(-16) }
                }
                tile("Lock Screen", 338, dark: true) { ChargeLockFace(theme: theme.forcedDark, state: state) }
            }
            .padding(.horizontal, 16)
        }
    }

    private var daysToChristmas: Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let y = cal.component(.year, from: today)
        let xmas = [y, y + 1].compactMap { cal.date(from: DateComponents(year: $0, month: 12, day: 25)) }.first { $0 >= today } ?? today
        return cal.dateComponents([.day], from: today, to: xmas).day ?? 0
    }

    private func tile<C: View>(_ name: String, _ width: CGFloat, height: CGFloat = 158, art: Bool = false, dark: Bool = false, photo: Int? = nil, @ViewBuilder _ c: () -> C) -> some View {
        VStack(spacing: 6) {
            ZStack {
                if let n = photo, let img = theme.widgetPhoto(n) {
                    Image(uiImage: img).resizable().scaledToFill().blur(radius: n == 2 ? 0 : 10)
                        .overlay(Color.black.opacity(0.4))
                } else if art { ThemeArt(theme: theme) } else if dark { Color.black.opacity(0.85) } else { theme.c0 }
                c().padding(16)
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.1)))
            .scaleEffect(0.7)
            .frame(width: width * 0.7, height: height * 0.7)
            Text(name).font(.caption).foregroundStyle(.secondary)
        }
    }
}


/// Every bundled photo with its photographer and license. Tapping opens the source page.
struct PhotoCreditsView: View {
    private var rows: [(String, StockArt.Credit)] { StockArt.credits.sorted { $0.key < $1.key } }
    var body: some View {
        List(rows, id: \.0) { name, c in
            let title = (c.title ?? name).replacingOccurrences(of: "File:", with: "")
            VStack(alignment: .leading, spacing: 2) {
                if let s = c.source_page, let u = URL(string: s) {
                    Link(title, destination: u).font(.subheadline.weight(.medium)).lineLimit(2)
                } else {
                    Text(title).font(.subheadline.weight(.medium)).lineLimit(2)
                }
                Text([c.author.map { "by \($0)" }, c.license].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .navigationTitle("Photo credits")
    }
}
