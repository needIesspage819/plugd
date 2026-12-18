import SwiftUI
import UserNotifications

@main
struct PlugdApp: App {
    @StateObject private var app = AppState.shared
    @StateObject private var battery = BatteryMonitor.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .onOpenURL { url in
                    switch url.host {
                    case "charge": app.showCharging = true
                    case "wallset": NotificationCenter.default.post(name: .plugdWallpaperSet, object: url)
                    case "theme":
                        if let t = PlugdTheme.fromShareURL(url) {
                            app.saveCustomTheme(t); app.apply(t); app.tab = .themes
                        } else { app.flash("That theme link is broken") }
                    case "themes": app.tab = .themes
                    case "icons": app.tab = .icons
                    case "walls", "wallpapers": app.tab = .walls
                    default: app.tab = .home
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .plugdShowCharging)) { _ in app.showCharging = true }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { syncCharging(opening: true); ProfileServer.shared.resumeIfNeeded(); InstalledApps.refresh() }
                }
                .onChange(of: battery.isCharging) { _, _ in syncCharging(opening: false) }
                .onChange(of: battery.level) { _, _ in updateActivity() }
                .onChange(of: battery.rate) { _, _ in updateActivity() }
                // Switches apply now, not at the next 1% change (updateActivity re-plans or cancels both).
                .onChange(of: app.liveActivity) { _, _ in updateActivity() }
                .onChange(of: app.notifyFull) { _, _ in updateActivity() }
                .onChange(of: app.notify80) { _, _ in updateActivity() }
                .onChange(of: app.themeID) { _, _ in
                    if !Snapshot.isOn, battery.isCharging, app.liveActivity { LiveActivityManager.restart(battery.state) }
                }
        }
    }

    private func syncCharging(opening: Bool) {
        guard !Snapshot.isOn else { return }
        battery.read()
        if UserDefaults.standard.bool(forKey: "plugd.pendingCharge") {
            UserDefaults.standard.set(false, forKey: "plugd.pendingCharge")
            app.showCharging = true
        }
        if battery.isCharging {
            if opening && app.autoChargeScreen && app.onboarded { app.showCharging = true }
            updateActivity()
        } else {
            LiveActivityManager.endUnplugged(level: battery.level)
            ChargeNotifier.cancel()
        }
    }

    private func updateActivity() {
        guard !Snapshot.isOn, battery.isCharging else { return }
        if app.liveActivity { LiveActivityManager.startOrUpdate(battery.state) } else { LiveActivityManager.endAll() }
        ChargeNotifier.schedule(level: battery.level, minutesToFull: battery.minutesToFull, rate: battery.rate,
                                full: app.notifyFull, eighty: app.notify80)
    }
}

struct RootView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        let t = app.theme
        ZStack(alignment: .top) {
            if Snapshot.screen == "preview-home" {
                ZStack { ThemeArt(theme: t); HomeScreenMock(theme: t, showWallpaper: false) }.ignoresSafeArea()
            } else if Snapshot.screen == "clocks" {
                // CI check for the live clock fonts: two faces and the raw timer text.
                VStack(spacing: 24) {
                    ClockFace(theme: t, date: .now).frame(width: 300, height: 300)
                    AlarmClockFace(theme: t, date: .now).frame(width: 260, height: 260)
                    Text(TickHand.reference, style: .timer).font(.title3.monospacedDigit()).foregroundStyle(.white)
                    // font check: loaded? and does plain text shape into a hand?
                    Text(["PlugdHour", "PlugdMinute", "PlugdSecond"].map { "\($0)=\(UIFont(name: $0, size: 12) != nil)" }.joined(separator: " "))
                        .font(.caption2).foregroundStyle(.yellow)
                    // which ways of drawing make the font clock work? A plain, B mono, C UIFont, D interval, E static
                    HStack(spacing: 8) {
                        Text(TickHand.reference, style: .timer).font(.custom("PlugdSecond", fixedSize: 64)).frame(width: 64, height: 64).border(.yellow)
                        Text(TickHand.reference, style: .timer).font(.custom("PlugdSecond", fixedSize: 64)).monospacedDigit().frame(width: 64, height: 64).border(.yellow)
                        Text(TickHand.reference, style: .timer).font(Font(UIFont(name: "PlugdSecond", size: 64) ?? .systemFont(ofSize: 9))).frame(width: 64, height: 64).border(.yellow)
                        Text(timerInterval: TickHand.reference...TickHand.reference.addingTimeInterval(172_800), countsDown: false).font(.custom("PlugdSecond", fixedSize: 64)).frame(width: 64, height: 64).border(.yellow)
                        Text("37:42:17").font(.custom("PlugdSecond", fixedSize: 64)).fixedSize().frame(width: 64, height: 64).border(.yellow)
                    }
                    Text("A plain  B mono  C uifont  D interval  E static").font(.caption2).foregroundStyle(.yellow)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)
            } else if Snapshot.screen == "live-activity" {
                ChargeLiveGallery(theme: t)
            } else if Snapshot.screen?.hasPrefix("widget-wall") == true {
                WidgetWall(theme: t, page: WidgetWall.page(Snapshot.screen))
            } else if Snapshot.screen == "automations" {
                AutomationsSheet(theme: t)
            } else if Snapshot.screen == "preview-lock" {
                ZStack { ThemeArt(theme: t); LockScreenMock(theme: t) }.ignoresSafeArea()
            } else if app.onboarded {
                TabView(selection: $app.tab) {
                    Tab("Home", systemImage: "house.fill", value: AppTab.home) { HomeView() }
                    Tab("Themes", systemImage: "paintpalette.fill", value: AppTab.themes) { ThemesView() }
                    Tab("Icons", systemImage: "square.grid.2x2.fill", value: AppTab.icons) { IconsView() }
                    Tab("Walls", systemImage: "photo.fill", value: AppTab.walls) { WallpapersView() }
                    Tab("Charge", systemImage: "bolt.fill", value: AppTab.charge) { ChargeView() }
                }
                .tint(t.accent)
                // Glass tab bar shrinks while you scroll, so the art gets the screen.
                .tabBarMinimizeBehavior(.onScrollDown)
                .onChange(of: app.tab) { _, _ in Haptics.select() }
            } else {
                OnboardingView().transition(.opacity)
            }

            if let toast = app.toast {
                ToastView(theme: t, text: toast)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .preferredColorScheme(t.scheme)
        .fontDesign(t.fontDesign)
        .fullScreenCover(isPresented: $app.showCharging) { ChargingScreenView().environmentObject(app) }
        .onAppear(perform: applySnapshot)
    }

    /// GitHub screenshot runs pick a screen with launch arguments.
    private func applySnapshot() {
        guard let s = Snapshot.screen else { return }
        if s.hasPrefix("photo-"), s != "photo-maker", let t = PhotoThemeMaker.demoTheme() {
            app.saveCustomTheme(t); app.apply(t)
        }
        switch s {
        case "photo-icons": app.tab = .icons
        case "photo-detail": app.tab = .themes
        case "themes", "theme-detail", "theme-create", "apply-all", "photo-maker", "theme-sections", "theme-mixer": app.tab = .themes
        case "icons", "icons-export", "icons-home": app.tab = .icons
        case "walls", "wall-detail", "live-detail", "object-studio": app.tab = .walls
        case "charge": app.tab = .charge
        case "settings": app.tab = .home // HomeView opens the Settings sheet
        case "charging": app.showCharging = true
        default: app.tab = .home
        }
    }
}

/// Local alerts at 80% and 100%, scheduled from the time-to-full guess.
@MainActor
enum ChargeNotifier {
    private static var asked = false

    static func schedule(level: Double, minutesToFull: Double?, rate: Double?, full: Bool, eighty: Bool) {
        let center = UNUserNotificationCenter.current()
        guard full || eighty, let minutes = minutesToFull else { cancel(); return }
        let needsAsk = !asked
        asked = true
        Task {
            if needsAsk { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }
            center.removePendingNotificationRequests(withIdentifiers: ["plugd.full", "plugd.80"])
            if full, minutes > 1 {
                add(center, "plugd.full", "Fully charged", "Your iPhone is at 100%.", minutes * 60)
            }
            if eighty, level < 0.8 {
                let r = max(rate ?? ChargeMath.defaultRate, 0.001)
                let m = (0.8 - level) / r
                if m > 1 { add(center, "plugd.80", "80% charged", "Unplug now to go easy on your battery.", m * 60) }
            }
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["plugd.full", "plugd.80"])
    }

    private static func add(_ c: UNUserNotificationCenter, _ id: String, _ title: String, _ body: String, _ secs: Double) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        c.add(UNNotificationRequest(identifier: id, content: content,
                                    trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(secs, 5), repeats: false)))
    }
}
