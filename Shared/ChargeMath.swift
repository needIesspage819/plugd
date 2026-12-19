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
    /// Phones charge slower past 80%: that part runs at this share of the speed.
    static let taper = 0.4

    /// Level turned into "work done", so 64% -> 80% and 80% -> 100% sit on one straight line.
    /// A rate in effort per minute is the fast-part rate the rest of Plugd uses.
    static func effort(_ level: Double) -> Double {
        level <= 0.8 ? level : 0.8 + (level - 0.8) / taper
    }

    /// Minutes until 100%. Past 80% the phone runs at `taper` speed.
    static func minutesToFull(level: Double, rate: Double) -> Double {
        max(0, effort(1) - effort(min(max(level, 0), 1))) / max(rate, 0.001)
    }

    /// Least-squares slope of effort over time (per minute) from (date, level) readings.
    /// nil until there are 3+ readings over 2+ minutes and 2%+ gained, so one 1% tick can't fake a rate.
    static func fitRate(_ samples: [(date: Date, level: Double)]) -> Double? {
        guard samples.count >= 3, let first = samples.first, let last = samples.last,
              last.date.timeIntervalSince(first.date) >= 120, last.level - first.level >= 0.02 else { return nil }
        let xs = samples.map { $0.date.timeIntervalSince(first.date) / 60 }
        let ys = samples.map { effort($0.level) }
        let n = Double(xs.count)
        let mx = xs.reduce(0, +) / n
        let my = ys.reduce(0, +) / n
        var num = 0.0
        var den = 0.0
        for i in xs.indices {
            num += (xs[i] - mx) * (ys[i] - my)
            den += (xs[i] - mx) * (xs[i] - mx)
        }
        guard den > 0 else { return nil }
        // 0.05%..6% a minute covers a trickle USB port up to the fastest charger.
        return min(max(num / den, 0.0005), 0.06)
    }

    /// Blends a new reading into the old rate so the "full in" time glides instead of jumping.
    static func smooth(old: Double?, new: Double) -> Double {
        guard let old else { return new }
        return old * 0.7 + new * 0.3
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
        let full = charging && lvl >= 0.995
        let usedRate = rate ?? SharedStore.object("plugd.lastRate") as? Double ?? defaultRate
        let minutes = (charging && !full) ? max(minutesToFull(level: lvl, rate: usedRate), 1) : 0
        let fullAt = now.addingTimeInterval(minutes * 60)
        let remaining = fullAt.timeIntervalSince(now)
        let fillStart: Date
        if remaining <= 0 {
            fillStart = now.addingTimeInterval(-3600)
        } else {
            // Made-up start so a timer bar shows `lvl` right now and reaches the end at `fullAt`.
            fillStart = now.addingTimeInterval(-(lvl * remaining / (1 - lvl)))
        }
        return .init(level: full ? 1 : lvl,
                     updatedAt: now,
                     fullAt: fullAt,
                     fillStart: min(fillStart, now),
                     isCharging: charging,
                     speed: speed(rate: rate).rawValue)
    }

    /// Round the displayed % only. A UIKit Float can widen just below its nominal half-percent.
    /// Preserve every other rounding boundary; never add a blanket offset to the real reading.
    static func displayPercent(_ level: Double) -> Int {
        guard level.isFinite else { return 0 }
        let bounded = min(max(level, 0), 1)
        let percent = bounded * 100
        let whole = Int(percent)
        let halfway = (Double(whole) + 0.5) / 100
        if bounded == halfway || bounded == Double(Float(halfway)) { return whole + 1 }
        return Int(percent.rounded())
    }

    static func timeText(minutes: Double) -> String {
        let m = Int(minutes.rounded())
        if m < 60 { return "\(m) min" }
        return "\(m / 60) h \(m % 60) min"
    }

    /// Quick asserts for the maths above (DEBUG builds only).
    static func selfCheck() {
        assert(displayPercent(Double(Float(0.755))) == 76, "nominal UIKit half-percent rounds up")
        assert(displayPercent(Double(Float(0.755).nextDown)) == 75, "a genuinely lower reading stays lower")
        assert(displayPercent(Double(Float(0.75))) == 75, "no one-percent offset")
        assert(abs(minutesToFull(level: 0.8, rate: 0.01) - 50) < 0.001, "80->100 at 1%/min takes 50 min")
        assert(abs(minutesToFull(level: 0.5, rate: 0.01) - 80) < 0.001, "50->100 at 1%/min takes 80 min")
        let t0 = Date(timeIntervalSinceReferenceDate: 0)
        let line = (0..<6).map { (date: t0.addingTimeInterval(Double($0) * 60), level: 0.5 + Double($0) * 0.01) }
        assert(abs((fitRate(line) ?? 0) - 0.01) < 0.0001, "straight 1%/min line fits 1%/min")
        let top = (0..<6).map { (date: t0.addingTimeInterval(Double($0) * 60), level: 0.82 + Double($0) * 0.008) }
        assert(abs((fitRate(top) ?? 0) - 0.02) < 0.0001, "0.8%/min past 80% means a 2%/min charger")
        assert(fitRate(Array(line.prefix(2))) == nil, "two readings are not enough")
        let s = state(level: 1, rate: 0.01, charging: true, now: t0)
        assert(s.fullAt == t0 && s.level == 1, "full shows full now")
    }
}
