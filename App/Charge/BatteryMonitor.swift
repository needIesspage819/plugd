import Foundation
import UIKit
import Combine

/// Watches battery % and charging, and learns how fast this charger fills the phone.
@MainActor
final class BatteryMonitor: ObservableObject {
    static let shared = BatteryMonitor()
    @Published private(set) var level: Double = 0
    @Published private(set) var isCharging = false
    @Published private(set) var hasKnownChargeState = false
    @Published private(set) var isFull = false
    /// Fraction per minute seen this session; nil until enough data.
    @Published private(set) var rate: Double?
    /// Low Power Mode: the charging show drops to 30 fps and skips the live background.
    @Published private(set) var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var samples: [(date: Date, level: Double)] = []
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: UIDevice.batteryLevelDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.read() }
        })
        observers.append(center.addObserver(forName: UIDevice.batteryStateDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.read() }
        })
        observers.append(center.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled }
        })
        #if DEBUG
        ChargeMath.selfCheck()
        #endif
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.read() }
        }
        read()
    }

    var hasReading: Bool { UIDevice.current.batteryLevel >= 0 }

    var state: ChargeAttributes.ContentState {
        ChargeMath.state(level: level, rate: rate, charging: isCharging)
    }

    var minutesToFull: Double? {
        guard isCharging, !isFull else { return nil }
        let r = rate ?? SharedStore.object("plugd.lastRate") as? Double ?? ChargeMath.defaultRate
        return ChargeMath.minutesToFull(level: level, rate: r)
    }

    /// Session history for the chart: (time, level).
    @Published private(set) var history: [BatteryPoint] = BatteryPoint.load()

    func read() {
        if Snapshot.isOn {
            level = 0.64; isCharging = true; isFull = false; rate = 0.011
            hasKnownChargeState = true
            if history.isEmpty { history = BatteryPoint.demo() }
            return
        }
        defer { logPoint() }
        let device = UIDevice.current
        let raw = device.batteryLevel
        if raw >= 0 { level = Double(raw) }
        let wasCharging = isCharging
        let chargeState = device.batteryState
        let known = chargeState != .unknown
        if hasKnownChargeState != known { hasKnownChargeState = known }
        switch chargeState {
        case .charging:
            isCharging = true; isFull = false
        case .full:
            isCharging = true; isFull = true
        default:
            isCharging = false; isFull = false
        }
        if isCharging && !wasCharging { samples.removeAll(); rate = nil }
        guard isCharging, !isFull, raw >= 0 else { return }
        let now = Date()
        guard samples.last?.level != level else { return }
        samples.append((now, level))
        if samples.count > 120 { samples.removeFirst(samples.count - 120) }
        learnRate()
    }

    /// Fits the last 15 minutes of readings and blends it into the running rate.
    private func learnRate() {
        let cutoff = Date().addingTimeInterval(-15 * 60)
        let recent = samples.filter { $0.date >= cutoff }
        guard let fit = ChargeMath.fitRate(recent.count >= 3 ? recent : samples) else { return }
        let r = ChargeMath.smooth(old: rate, new: fit)
        rate = r
        UserDefaults.standard.set(r, forKey: "plugd.lastRate"); SharedStore.mirror(r, "plugd.lastRate")
    }

    private func logPoint() {
        guard hasReading else { return }
        let now = Date()
        if let last = history.last, now.timeIntervalSince(last.date) < 300, last.charging == isCharging,
           abs(last.level - level) < 0.01 { return }
        history.append(BatteryPoint(date: now, level: level, charging: isCharging))
        let cutoff = now.addingTimeInterval(-48 * 3600)
        history.removeAll { $0.date < cutoff }
        BatteryPoint.save(history)
    }
}

/// One saved battery reading for the 48 h chart.
struct BatteryPoint: Codable, Hashable, Identifiable {
    var date: Date
    var level: Double
    var charging: Bool
    var id: Date { date }

    static let key = "plugd.history"
    static func load() -> [BatteryPoint] {
        guard let d = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([BatteryPoint].self, from: d)) ?? []
    }
    static func save(_ list: [BatteryPoint]) {
        if let d = try? JSONEncoder().encode(list) { UserDefaults.standard.set(d, forKey: key) }
    }
    static func demo() -> [BatteryPoint] {
        let now = Date()
        var out: [BatteryPoint] = []
        var lvl = 0.92
        for i in stride(from: 36, through: 0, by: -1) {
            let d = now.addingTimeInterval(Double(-i) * 1800)
            let charging = i < 4 || (i > 20 && i < 25)
            lvl = charging ? min(1, lvl + 0.09) : max(0.12, lvl - 0.035)
            out.append(BatteryPoint(date: d, level: i == 0 ? 0.64 : lvl, charging: charging))
        }
        return out
    }
}
