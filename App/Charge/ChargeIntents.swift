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
        AutoTrack.chargeTimer.mark()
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

/// Plug-in and unplug as one action each. Safe to run twice: iOS can fire a charger
/// automation more than once, and a missed unplug must not lose the theme to go back to.
@MainActor
enum ChargeChain {
    /// Theme to put back on unplug. Only written by the first plug-in of a charge.
    static let beforeKey = "plugd.chain.before"

    static func plugIn(theme: PlugdTheme?, timer: Bool) -> WallSpec {
        let d = UserDefaults.standard
        let app = AppState.shared
        if let theme, theme.id != app.themeID {
            if d.string(forKey: beforeKey) == nil { d.set(app.themeID, forKey: beforeKey) }
            IntentWall.switchTo(theme)
        }
        if timer {
            let battery = BatteryMonitor.shared
            battery.read()
            // startOrUpdate updates a running timer instead of adding a second one.
            LiveActivityManager.startOrUpdate(ChargeMath.state(level: battery.level, rate: battery.rate, charging: true))
            AutoTrack.chargeTimer.mark()
        }
        AutoTrack.chargerOn.mark()
        return WallpaperMaker.stored(WallpaperMaker.chargingKey) ?? IntentWall.spec(app.theme, charging: true)
    }

    static func unplug(endTimer: Bool) -> WallSpec {
        let d = UserDefaults.standard
        let app = AppState.shared
        if let id = d.string(forKey: beforeKey) {
            d.removeObject(forKey: beforeKey)
            let back = ThemeLibrary.theme(id: id, custom: app.customThemes)
            // A deleted theme resolves to the fallback: keep the current one instead.
            if back.id == id, id != app.themeID { IntentWall.switchTo(back) }
        }
        if endTimer {
            let battery = BatteryMonitor.shared
            battery.read()
            LiveActivityManager.endUnplugged(level: battery.level)
            ChargeNotifier.cancel()
        }
        AutoTrack.chargerOff.mark()
        return WallpaperMaker.stored(WallpaperMaker.normalKey) ?? IntentWall.spec(app.theme)
    }
}

/// Everything for "Charger Is Connected": Lock Screen charge timer, optional charging theme,
/// and the charging wallpaper for Set Wallpaper.
struct PluggedInIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Plugd Plugged In"
    static var description = IntentDescription("Use in a Charger Is Connected automation. Starts the Lock Screen charge % and time to full, can switch to a charging theme, and gives back the charging wallpaper for Set Wallpaper. Running it twice does no harm.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Charging theme (optional)") var theme: ThemeEntity?
    @Parameter(title: "Lock Screen charge timer", default: true) var timer: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Plugd plugged in") {
            \.$theme
            \.$timer
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let spec = ChargeChain.plugIn(theme: theme?.theme, timer: timer)
        return .result(value: try IntentWall.file(spec, name: "charging"))
    }
}

/// Everything for "Charger Is Disconnected": ends the timer, puts your theme back, normal wallpaper.
struct UnpluggedIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Plugd Unplugged"
    static var description = IntentDescription("Use in a Charger Is Disconnected automation. Ends the Lock Screen charge timer, puts back the theme you had before Plugged In, and gives back the normal wallpaper for Set Wallpaper. Running it twice does no harm.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "End charge timer", default: true) var endTimer: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Plugd unplugged") {
            \.$endTimer
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let spec = ChargeChain.unplug(endTimer: endTimer)
        return .result(value: try IntentWall.file(spec, name: "normal"))
    }
}
