import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var guide: AutomationGuide.Kind?
    @State private var confirmReset = false
    @State private var showSetupCheckpoint = false

    var body: some View {
        let t = app.theme
        NavigationStack {
            ZStack {
                ScreenBackground(theme: t)
                ScrollView {
                    VStack(alignment: .leading, spacing: 34) {
                        HStack {
                            Text("Settings")
                                .font(.system(size: 34, weight: .bold, design: t.fontDesign))
                                .foregroundStyle(t.ink)
                            Spacer()
                            Button { Haptics.tap(); dismiss() } label: { GlassIcon(symbol: "xmark") }
                                .buttonStyle(PressStyle())
                                .accessibilityLabel("Done")
                        }
                        header(t)

                        SettingsCard(theme: t) {
                            SettingButton(theme: t, title: "Save and restore setup", symbol: "archivebox") {
                                showSetupCheckpoint = true
                            }
                            .accessibilityIdentifier("plugd.settings.checkpoint")
                        }

                        group(t, "Widgets") {
                            VStack(alignment: .leading, spacing: 18) {
                                WidgetGallery(theme: t)
                                    .padding(.horizontal, -20)
                                    .scrollClipDisabled()
                                VStack(alignment: .leading, spacing: 14) {
                                    step(t, 1, "Long-press your Home Screen › Edit › Add Widget › Plugd.")
                                    step(t, 2, "Pick a theme in each widget's settings.")
                                    step(t, 3, "Floating Sticker: set the theme's wallpaper, then pick its spot under Blend with wallpaper. Nudge it if the edge shows.")
                                }
                                .card(t, padding: 18, radius: 26)
                            }
                        }

                        group(t, "Automations") {
                            SettingsCard(theme: t) {
                                SettingButton(theme: t, title: "Open Plugd on plug-in", symbol: "bolt.badge.automatic") { guide = .charging }
                                SettingDivider(theme: t)
                                SettingButton(theme: t, title: "Charging wallpaper", symbol: "photo.on.rectangle.angled") { guide = .wallpaper }
                                SettingDivider(theme: t)
                                SettingButton(theme: t, title: "Change theme on a schedule", symbol: "calendar.badge.clock") { guide = .theme }
                                SettingDivider(theme: t)
                                SettingButton(theme: t, title: "New wallpaper every day", symbol: "shuffle") { guide = .shuffle }
                            }
                        }

                        group(t, "Feel") {
                            SettingsCard(theme: t) {
                                SettingToggle(theme: t, title: "Haptics", symbol: "hand.tap.fill", isOn: $app.haptics)
                                SettingDivider(theme: t)
                                SettingToggle(theme: t, title: "Charging screen when opened on charger", symbol: "bolt.circle.fill", isOn: $app.autoChargeScreen)
                                SettingDivider(theme: t)
                                SettingToggle(theme: t, title: "Keep screen on while charging", symbol: "sun.max.fill", isOn: $app.keepAwake)
                                SettingDivider(theme: t)
                                SettingToggle(theme: t, title: "Show seconds", symbol: "clock.fill", isOn: $app.showSeconds)
                            }
                        }

                        group(t, "Alerts") {
                            SettingsCard(theme: t) {
                                SettingToggle(theme: t, title: "Charged to 100%", symbol: "battery.100.bolt", isOn: $app.notifyFull)
                                SettingDivider(theme: t)
                                SettingToggle(theme: t, title: "Charged to 80%", symbol: "leaf.fill", isOn: $app.notify80)
                                SettingDivider(theme: t)
                                SettingButton(theme: t, title: "Remind me before signing runs out", symbol: "signature") { scheduleExpiryReminder() }
                            }
                        }

                        group(t, "Help") {
                            SettingsCard(theme: t) {
                                help(t, "Use real icons without copies", "Hold the Home Screen background and choose Edit → Customize → Clear or Tinted. Your installed apps stay in place and keep their normal behavior.")
                                SettingDivider(theme: t)
                                help(t, "Custom art without a Safari detour", "Use Plugd’s icon art with Apple Shortcuts → Open App. Choose the real app, then Add to Home Screen and pick the photo. iOS may show a Shortcuts banner. Optional browser-based profiles work differently.")
                                SettingDivider(theme: t)
                                help(t, "Keep your original layout", "Create custom icons on a separate page. In Home Screen edit mode, tap the page dots to hide or show pages without deleting them. Plugd can’t rewind your app positions.")
                                SettingDivider(theme: t)
                                help(t, "App stops opening after signing expires?", "If you used Sideloadly, reinstall over Plugd with the same Apple Account and bundle ID. Don’t delete it just to renew; deleting the app can remove local data.")
                            }
                        }

                        group(t, "Credits") {
                            SettingsCard(theme: t) {
                                NavigationLink {
                                    PhotoCreditsView().toolbar(.visible, for: .navigationBar)
                                } label: {
                                    SettingRow(theme: t, title: "Photo credits (\(StockArt.credits.count))", symbol: "camera.fill") { SettingChevron(theme: t) }
                                }
                                .buttonStyle(PressStyle())
                                SettingDivider(theme: t)
                                DisclosureGroup {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("Theme photos are from Wikimedia Commons under free licenses (CC0, CC BY, CC BY-SA). Each photographer is listed in Photo credits.")
                                        Text("Some hero wallpapers are AI-made for Plugd. 3D icon art is Microsoft Fluent Emoji (MIT).")
                                        Text("Open-source palettes (MIT): Dracula, Nord, Catppuccin, gruvbox, Tokyo Night, Rosé Pine, Solarized, Everforest, Kanagawa, SynthWave '84, Atom One Dark, Night Owl.")
                                        Text("App names belong to their owners.")
                                    }
                                    .font(.system(size: 15, design: t.fontDesign))
                                    .foregroundStyle(t.ink.opacity(0.85))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.top, 8)
                                } label: {
                                    SettingLabel(theme: t, title: "Art and licenses", symbol: "doc.text.fill")
                                }
                                .padding(.horizontal, 14).padding(.vertical, 12)
                            }
                        }

                        VStack(spacing: 14) {
                            Button { Haptics.tap(); app.onboarded = false; dismiss() } label: {
                                Label("Show welcome again", systemImage: "sparkles")
                            }
                            .buttonStyle(SecondaryButtonStyle(theme: t))
                            Button(role: .destructive) { confirmReset = true } label: {
                                Text("Reset all settings")
                                    .font(.system(size: 16, weight: .semibold, design: t.fontDesign))
                                    .foregroundStyle(.red)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                            }
                        }
                        Spacer(minLength: 30)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: Binding(get: { guide.map(GuideBox.init) }, set: { guide = $0?.kind })) { box in
                AutomationGuide(kind: box.kind).environmentObject(app)
            }
            .sheet(isPresented: $showSetupCheckpoint) { SetupCheckpointView().environmentObject(app) }
            .confirmationDialog("Reset Plugd?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset", role: .destructive) { reset() }
            } message: { Text("Your own themes and icon picks are kept.") }
        }
        .tint(t.accent)
    }

    /// The theme's art with the app name on it, like the onboarding's first page.
    private func header(_ t: PlugdTheme) -> some View {
        ZStack(alignment: .bottomLeading) {
            ThemeArt(theme: t).allowsHitTesting(false)
            LinearGradient(stops: [.init(color: .clear, location: 0.35), .init(color: .black.opacity(0.8), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            HStack(spacing: 16) {
                Image("PlugdLogo").resizable().frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.4), radius: 14, y: 6)
                VStack(alignment: .leading, spacing: 4) {
                    Kicker(text: "Version \(version)")
                    Text("Plugd")
                        .font(.system(size: 38, weight: .bold, design: t.fontDesign))
                        .foregroundStyle(.white)
                }
            }
            .padding(20)
            if let d = ProvisionInfo.expiry {
                Label("Signed until \(d.formatted(date: .abbreviated, time: .omitted))", systemImage: "signature")
                    .font(.system(size: 13, weight: .bold, design: t.fontDesign))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .environment(\.colorScheme, .dark)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(16)
            }
        }
        .frame(height: 230)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
    }

    private func group<C: View>(_ t: PlugdTheme, _ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(theme: t, title: title)
            content()
        }
    }

    private func step(_ t: PlugdTheme, _ n: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(n)")
                .font(.system(size: 14, weight: .heavy, design: t.fontDesign))
                .foregroundStyle(t.onAccent)
                .frame(width: 26, height: 26)
                .background(Circle().fill(t.accent))
            Text(text)
                .font(.system(size: 16, weight: .medium, design: t.fontDesign))
                .foregroundStyle(t.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func help(_ t: PlugdTheme, _ q: String, _ a: String) -> some View {
        DisclosureGroup {
            Text(a)
                .font(.system(size: 15, design: t.fontDesign))
                .foregroundStyle(t.ink.opacity(0.85))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
        } label: {
            SettingLabel(theme: t, title: q, symbol: "questionmark")
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
    }

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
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

// MARK: - Roomy setting rows (also used by the Charge tab)

/// Tinted icon and a big label.
struct SettingLabel: View {
    let theme: PlugdTheme
    let title: String
    let symbol: String
    var body: some View {
        HStack(spacing: 14) {
            IconBadge(theme: theme, symbol: symbol, size: 36)
            Text(title)
                .font(.system(size: 17, weight: .semibold, design: theme.fontDesign))
                .foregroundStyle(theme.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One row: icon, label, and whatever sits on the right.
struct SettingRow<Trailing: View>: View {
    let theme: PlugdTheme
    let title: String
    let symbol: String
    @ViewBuilder let trailing: Trailing
    var body: some View {
        HStack(spacing: 12) {
            SettingLabel(theme: theme, title: title, symbol: symbol)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

struct SettingToggle: View {
    let theme: PlugdTheme
    let title: String
    let symbol: String
    @Binding var isOn: Bool
    var body: some View {
        SettingRow(theme: theme, title: title, symbol: symbol) {
            Toggle(title, isOn: $isOn).labelsHidden().tint(theme.accent)
                .onChange(of: isOn) { Haptics.tap() }
        }
    }
}

struct SettingChevron: View {
    let theme: PlugdTheme
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(theme.ink.opacity(0.35))
    }
}

struct SettingButton: View {
    let theme: PlugdTheme
    let title: String
    let symbol: String
    let action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            SettingRow(theme: theme, title: title, symbol: symbol) { SettingChevron(theme: theme) }
        }
        .buttonStyle(PressStyle())
    }
}

struct SettingDivider: View {
    let theme: PlugdTheme
    var body: some View {
        Rectangle().fill(theme.ink.opacity(0.08)).frame(height: 1).padding(.leading, 64)
    }
}

/// A group of rows on one card.
struct SettingsCard<Content: View>: View {
    let theme: PlugdTheme
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .card(theme, padding: 4, radius: 26)
    }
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
                if let artTile = ArtTileImage(theme: theme) {
                    tile("Art tile", 338) { artTile.padding(-16) }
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
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(theme.ink.opacity(0.1)))
            .scaleEffect(0.7)
            .frame(width: width * 0.7, height: height * 0.7)
            Text(name).font(.system(size: 14, weight: .semibold, design: theme.fontDesign)).foregroundStyle(theme.ink.opacity(0.85))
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
