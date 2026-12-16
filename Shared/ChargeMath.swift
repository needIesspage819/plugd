import Foundation

enum ChargeSpeed: String {
    case learning = "Learning"
    case slow = "Slow"
    case normal = "Normal"
    case fast = "Fast"
}

/// iOS gives no charger watts, so Plugd guesses from how fast the % goes up.
enum ChargeMath {
    /// Fallback guess before Plugd has seen this charger: 1% a minute.
    static let defaultRate = 0.01

    /// Minutes until 100%. Phones charge slower past 80%, so that part runs at 40% speed.
    static func minutesToFull(level: Double, rate: Double) -> Double {
        let r = max(rate, 0.001)
        let fastPart = max(0, 0.8 - level)
        let slowPart = 1.0 - max(level, 0.8)
        return fastPart / r + max(0, slowPart) / (r * 0.4)
    }

    static func speed(rate: Double?) -> ChargeSpeed {
        guard let rate else { return .learning }
        let percentPerMinute = rate * 100
        if percentPerMinute < 0.6 { return .slow }
        if percentPerMinute < 1.3 { return .normal }
        return .fast
    }

    static func state(level: Double, rate: Double?, charging: Bool, now: Date = Date()) -> ChargeAttributes.ContentState {
        let lvl = min(max(level, 0), 1)
        let usedRate = rate ?? UserDefaults.standard.object(forKey: "plugd.lastRate") as? Double ?? defaultRate
        var minutes = charging ? minutesToFull(level: lvl, rate: usedRate) : 0
        minutes = max(minutes, 1)
        let fullAt = now.addingTimeInterval(minutes * 60)
        let remaining = fullAt.timeIntervalSince(now)
        let fillStart: Date
        if lvl >= 0.999 {
            fillStart = now.addingTimeInterval(-3600)
        } else {
            fillStart = now.addingTimeInterval(-(lvl * remaining / (1 - lvl)))
        }
        return .init(level: lvl,
                     updatedAt: now,
                     fullAt: fullAt,
                     fillStart: min(fillStart, now),
                     isCharging: charging,
                     speed: speed(rate: rate).rawValue)
    }

    static func timeText(minutes: Double) -> String {
        let m = Int(minutes.rounded())
        if m < 60 { return "\(m) min" }
        return "\(m / 60) h \(m % 60) min"
    }
}
