import AppIntents
import Foundation

// iOS never lets an app open itself when you plug in. A Shortcuts automation on
// "Charger Is Connected / Is Disconnected" can run these without opening Plugd.

/// Starts the Lock Screen and Dynamic Island charge timer without opening Plugd.
struct StartChargeTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Start Charge Timer"
    static var description = IntentDescription("Shows Plugd's battery % and time to full on the Lock Screen and Dynamic Island. Plugd stays closed.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let battery = BatteryMonitor.shared
        battery.read()
        // The plug-in automation can fire a moment before iOS says "charging", so trust it.
        LiveActivityManager.startOrUpdate(ChargeMath.state(level: battery.level, rate: battery.rate, charging: true))
        return .result()
    }
}

/// Ends the charge timer with a short "Unplugged" card.
struct EndChargeTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "End Charge Timer"
    static var description = IntentDescription("Ends Plugd's Lock Screen charge timer. Use it in a Charger Is Disconnected automation.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let battery = BatteryMonitor.shared
        battery.read()
        LiveActivityManager.endUnplugged(level: battery.level)
        ChargeNotifier.cancel()
        return .result()
    }
}
