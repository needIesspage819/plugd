import AppIntents

/// Shows up in Shortcuts as "Show Charging Screen". Use it in a
/// "When charger is connected" automation.
struct OpenChargingScreenIntent: AppIntent {
    static var title: LocalizedStringResource = "Show Charging Screen"
    static var description = IntentDescription("Opens Plugd's charging screen.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRouter.shared.showCharging = true
        return .result()
    }
}

struct PlugdShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenChargingScreenIntent(),
                    phrases: ["Show \(.applicationName) charging screen"],
                    shortTitle: "Charging Screen",
                    systemImageName: "bolt.fill")
    }
}
