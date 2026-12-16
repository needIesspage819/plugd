import Foundation
import UIKit
import Combine

/// Watches battery % and charging, and learns how fast this charger fills the phone.
@MainActor
final class BatteryMonitor: ObservableObject {
    static let shared = BatteryMonitor()
    @Published private(set) var level: Double = 0
    @Published private(set) var isCharging = false
    @Published private(set) var isFull = false
    /// Fraction per minute seen this session; nil until enough data.
    @Published private(set) var rate: Double?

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
        let r = rate ?? UserDefaults.standard.object(forKey: "plugd.lastRate") as? Double ?? ChargeMath.defaultRate
        return ChargeMath.minutesToFull(level: level, rate: r)
    }

    /// Session history for the chart: (time, level).
    @Published private(set) var history: [BatteryPoint] = BatteryPoint.load()

    func read() {
        if Snapshot.isOn {
            level = 0.64; isCharging = true; isFull = false; rate = 0.011
            if history.isEmpty { history = BatteryPoint.demo() }
            return
        }
        defer { logPoint() }
        let device = UIDevice.current
        let raw = device.batteryLevel
        if raw >= 0 { level = Double(raw) }
        let wasCharging = isCharging
        switch device.batteryState {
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
        if samples.last?.level != level { samples.append((now, level)) }
        if samples.count > 60 { samples.removeFirst(samples.count - 60) }
        learnRate()
    }

    private func learnRate() {
        guard let first = samples.first, let last = samples.last else { return }
        let minutes = last.date.timeIntervalSince(first.date) / 60
        let gained = last.level - first.level
        // Need at least 2 minutes and 2% of data before trusting it.
        guard minutes >= 2, gained >= 0.02 else { return }
        // Rates above 80% are slower; scale back to the fast-part rate.
        let r = (first.level >= 0.8) ? (gained / minutes) / 0.4 : gained / minutes
        rate = r
        UserDefaults.standard.set(r, forKey: "plugd.lastRate")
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
