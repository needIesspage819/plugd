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
                .onChange(of: battery.hasKnownChargeState) { _, known in
                    if known && !battery.isCharging { syncCharging(opening: false) }
                }
                .onChange(of: battery.level) { _, _ in updateActivity() }
                .onChange(of: battery.rate) { _, _ in updateActivity() }
                // Switches apply now, not at the next 1% change (updateActivity re-plans or cancels both).
                .onChange(of: app.liveActivity) { _, _ in updateActivity() }
                .onChange(of: app.notifyFull) { _, _ in updateActivity() }
                .onChange(of: app.notify80) { _, _ in updateActivity() }
                .onChange(of: app.themeID) { _, _ in
                    if !Snapshot.isOn, battery.isCharging, app.liveActivity {
                        LiveActivityManager.startOrUpdate(battery.state)
                    }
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
        guard battery.hasKnownChargeState else { return }
        if battery.isCharging {
            if opening && app.autoChargeScreen && app.onboarded { app.showCharging = true }
            updateActivity()
        } else {
            LiveActivityManager.endUnplugged(level: battery.hasReading ? battery.level : nil)
            ChargeNotifier.cancel()
        }
    }

    private func updateActivity() {
        guard !Snapshot.isOn else { return }
        if !app.liveActivity { LiveActivityManager.endAll() }
        guard battery.hasKnownChargeState, battery.isCharging, battery.hasReading else { return }
        if app.liveActivity { LiveActivityManager.startOrUpdate(battery.state) }
        ChargeNotifier.schedule(level: battery.level, minutesToFull: battery.minutesToFull, rate: battery.rate,
                                full: app.notifyFull, eighty: app.notify80)
    }
}

struct RootView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var tabMinimization: TabBarMinimizeBehavior {
        // Keep destinations in place while navigating by focus, scanning, or larger text.
        (voiceOver || switchControl || reduceMotion || typeSize.isAccessibilitySize) ? .never : .onScrollDown
    }

    var body: some View {
        let t = app.theme
        ZStack(alignment: .top) {
            if Snapshot.screen == "preview-home" {
                ZStack { ThemeArt(theme: t); HomeScreenMock(theme: t, showWallpaper: false) }.ignoresSafeArea()
            } else if Snapshot.screen == "clocks" {
                // CI check for the live clock faces.
                VStack(spacing: 24) {
                    ClockFace(theme: t, date: .now).frame(width: 300, height: 300)
                    AlarmClockFace(theme: t, date: .now).frame(width: 260, height: 260)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)
            } else if Snapshot.screen == "live-activity" {
                ChargeLiveGallery(theme: t)
            } else if Snapshot.screen?.hasPrefix("widget-wall") == true {
                WidgetWall(theme: t, page: WidgetWall.page(Snapshot.screen))
            } else if Snapshot.screen == "automations" {
                AutomationsSheet(theme: t)
            } else if Snapshot.screen == "apply-progress" {
                ApplyAllSheet(theme: t).environmentObject(app)
            } else if Snapshot.screen == "preview-lock" || Snapshot.screen == "preview-lock-alt" {
                let variant = Snapshot.screen == "preview-lock-alt" ? 1 : 0
                ZStack { ThemeArt(theme: t, variant: variant); LockScreenMock(theme: t, wallpaperVariant: variant) }.ignoresSafeArea()
            } else if app.onboarded {
                TabView(selection: $app.tab) {
                    Tab("Home", systemImage: "house.fill", value: AppTab.home) { HomeView() }
                    Tab("Themes", systemImage: "paintpalette.fill", value: AppTab.themes) { ThemesView() }
                    Tab("Create", systemImage: "plus.circle.fill", value: AppTab.create) { CreateView() }
                    Tab("Icons", systemImage: "square.grid.2x2.fill", value: AppTab.icons) { IconsView() }
                    Tab("Walls", systemImage: "photo.fill", value: AppTab.walls) { WallpapersView() }
                    Tab("Charge", systemImage: "bolt.fill", value: AppTab.charge) { ChargeView() }
                }
                .tint(t.accent)
                .tabBarMinimizeBehavior(tabMinimization)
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
        case "create": app.tab = .create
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
    private struct Alert: Sendable {
        let id: String
        let title: String
        let body: String
        let seconds: TimeInterval
    }

    private enum Authorization { case notAsked, requesting, finished }

    private static let ids = ["plugd.full", "plugd.80"]
    private static var authorization = Authorization.notAsked
    private static var latest: [Alert] = []
    private static var tail: Task<Void, Never>?

    static func schedule(level: Double, minutesToFull: Double?, rate: Double?, full: Bool, eighty: Bool) {
        guard full || eighty, let minutes = minutesToFull else { cancel(); return }
        var alerts: [Alert] = []
        if full, minutes > 1 {
            alerts.append(Alert(id: "plugd.full", title: "Fully charged", body: "Your iPhone is at 100%.", seconds: minutes * 60))
        }
        if eighty, level < 0.8 {
            let r = max(rate ?? ChargeMath.defaultRate, 0.001)
            let m = (0.8 - level) / r
            if m > 1 {
                alerts.append(Alert(id: "plugd.80", title: "80% charged", body: "Unplug now to go easy on your battery.", seconds: m * 60))
            }
        }
        guard !alerts.isEmpty else { cancel(); return }
        latest = alerts
        switch authorization {
        case .notAsked:
            authorization = .requesting
            // The permission dialog may stay open. It must not hold up a later cancel.
            replace([])
            Task.detached(priority: .utility) {
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                await authorizationFinished()
            }
        case .requesting:
            // The completion will reconcile the most recent charging sample or see a cancellation.
            break
        case .finished:
            replace(alerts)
        }
    }

    static func cancel() {
        latest = []
        replace([])
    }

    private static func authorizationFinished() {
        authorization = .finished
        if !latest.isEmpty { replace(latest) }
    }

    private static func replace(_ alerts: [Alert]) {
        let previous = tail
        let obsolete = ids.filter { id in !alerts.contains { $0.id == id } }
        previous?.cancel()
        // A Task inheriting MainActor still blocks the UI on synchronous framework IPC.
        tail = Task.detached(priority: .utility) {
            await previous?.value
            guard !Task.isCancelled else { return }
            let center = UNUserNotificationCenter.current()
            if !obsolete.isEmpty { center.removePendingNotificationRequests(withIdentifiers: obsolete) }
            for alert in alerts {
                guard !Task.isCancelled else { return }
                let content = UNMutableNotificationContent()
                content.title = alert.title
                content.body = alert.body
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(alert.seconds, 5), repeats: false)
                // The same identifier replaces a pending request; await submission before a newer cancel.
                try? await center.add(UNNotificationRequest(identifier: alert.id, content: content, trigger: trigger))
            }
        }
    }
}
