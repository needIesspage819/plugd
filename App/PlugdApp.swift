import SwiftUI

@main
struct PlugdApp: App {
    @StateObject private var battery = BatteryMonitor()
    @StateObject private var router = AppRouter.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(battery)
                .environmentObject(router)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    // plugd://charge opens the charging screen.
                    if url.host == "charge" { router.showCharging = true }
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { syncCharging() }
                }
                .onChange(of: battery.isCharging) { _, _ in syncCharging() }
                .onChange(of: battery.level) { _, _ in
                    if battery.isCharging { LiveActivityManager.startOrUpdate(battery.state) }
                }
                .onChange(of: battery.rate) { _, _ in
                    if battery.isCharging { LiveActivityManager.startOrUpdate(battery.state) }
                }
        }
    }

    private func syncCharging() {
        battery.read()
        if battery.isCharging {
            router.showCharging = true
            LiveActivityManager.startOrUpdate(battery.state)
        } else {
            LiveActivityManager.endAll()
        }
    }
}
