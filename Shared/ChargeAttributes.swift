import ActivityKit
import Foundation

/// Data shared by the app and the Live Activity on the Lock Screen.
struct ChargeAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// Battery level 0...1 when the app last updated.
        var level: Double
        /// When the app last updated.
        var updatedAt: Date
        /// Estimated time the battery hits 100%.
        var fullAt: Date
        /// Made-up start time so a timer bar shows `level` right now and reaches full at `fullAt`.
        var fillStart: Date
        var isCharging: Bool
        /// "Slow", "Normal", "Fast" or "Learning".
        var speed: String
    }

    var themeName: String
}
