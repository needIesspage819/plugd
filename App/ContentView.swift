import SwiftUI

struct ContentView: View {
    @EnvironmentObject var router: AppRouter

    var body: some View {
        TabView {
            Tab("Charge", systemImage: "bolt.fill") { ChargeHomeView() }
            Tab("Setup", systemImage: "checklist") { SetupView() }
            Tab("Info", systemImage: "info.circle") { InfoView() }
        }
        .tint(PlugdTheme.glow)
        .fullScreenCover(isPresented: $router.showCharging) {
            ChargingScreenView()
        }
    }
}

struct ChargeHomeView: View {
    @EnvironmentObject var battery: BatteryMonitor
    @EnvironmentObject var router: AppRouter

    var body: some View {
        ZStack {
            PlugdTheme.background.ignoresSafeArea()
            VStack(spacing: 28) {
                Text("Plugd")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(PlugdTheme.fill)
                LiquidRing(level: battery.level, charging: battery.isCharging)
                    .frame(width: 220, height: 220)
                Text(battery.isCharging ? "Charging" : "Not charging")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Button {
                    router.showCharging = true
                } label: {
                    Label("Open charging screen", systemImage: "bolt.fill")
                        .font(.headline)
                        .padding(.horizontal, 24).padding(.vertical, 14)
                        .background(PlugdTheme.fill, in: Capsule())
                        .foregroundStyle(.black)
                }
            }
        }
    }
}
