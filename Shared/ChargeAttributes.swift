import ActivityKit
import Foundation

/// Artwork inside Plugd’s charging card, not the system app badge.
enum ChargeActivityIcon: String, CaseIterable, Identifiable {
    case theme, bolt, plug, battery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .theme: "Theme object"
        case .bolt: "Bolt"
        case .plug: "Plug"
        case .battery: "Battery"
        }
    }

    var systemImage: String {
        switch self {
        case .theme, .bolt: "bolt.fill"
        case .plug: "powerplug.fill"
        case .battery: "battery.100percent.bolt"
        }
    }
}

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
        /// Optional, so a charging card created by an earlier build still decodes.
        var iconID: String? = nil

        var activityIcon: ChargeActivityIcon {
            iconID.flatMap(ChargeActivityIcon.init(rawValue:)) ?? .theme
        }

        func withIcon(_ icon: ChargeActivityIcon) -> Self {
            var update = self
            update.iconID = icon.rawValue
            return update
        }
    }

    var themeName: String
}
