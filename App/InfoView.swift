import SwiftUI
import UIKit

/// Test page: shows what the phone reports, so we can check features on each iPhone.
struct InfoView: View {
    @EnvironmentObject var battery: BatteryMonitor

    var body: some View {
        NavigationStack {
            List {
                Section("Battery") {
                    row("Level", battery.hasReading ? "\(Int((battery.level * 100).rounded()))%" : "Not available")
                    row("Charging", battery.isCharging ? (battery.isFull ? "Full" : "Yes") : "No")
                    row("Speed", ChargeMath.speed(rate: battery.rate).rawValue)
                    if let r = battery.rate {
                        row("Rate", String(format: "%.2f%% per min", r * 100))
                    }
                    if let m = battery.minutesToFull {
                        row("Time to full", ChargeMath.timeText(minutes: m))
                    }
                }
                Section("Live Activity") {
                    row("Allowed", LiveActivityManager.enabled ? "Yes" : "No")
                    Button("Start test Live Activity") {
                        // Fake 50% charge that fills in 30 minutes, to test the Lock Screen view unplugged.
                        let now = Date()
                        let state = ChargeAttributes.ContentState(
                            level: 0.5, updatedAt: now,
                            fullAt: now.addingTimeInterval(30 * 60),
                            fillStart: now.addingTimeInterval(-30 * 60),
                            isCharging: true, speed: "Test")
                        LiveActivityManager.startOrUpdate(state)
                    }
                    Button("End Live Activity", role: .destructive) { LiveActivityManager.endAll() }
                }
                Section("App") {
                    row("Version", (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "?")
                    row("iOS", UIDevice.current.systemVersion)
                    row("Theme", PlugdTheme.name)
                }
            }
            .navigationTitle("Info")
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
    }
}
