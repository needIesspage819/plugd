import ActivityKit
import Foundation

/// Starts, updates and ends the charge Live Activity.
@MainActor
enum LiveActivityManager {
    static var enabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    static var current: Activity<ChargeAttributes>? {
        Activity<ChargeAttributes>.activities.first { $0.activityState == .active }
    }

    static func startOrUpdate(_ state: ChargeAttributes.ContentState) {
        // Stale once the guess says full, so the Lock Screen can say "should be full" if Plugd stays asleep.
        let stale: Date? = state.fullAt > state.updatedAt ? state.fullAt : nil
        let content = ActivityContent(state: state, staleDate: stale)
        if let activity = current {
            Task { await activity.update(content) }
            return
        }
        guard enabled, AppState.shared.liveActivity else { return }
        do {
            _ = try Activity<ChargeAttributes>.request(
                attributes: ChargeAttributes(themeName: AppState.shared.theme.id),
                content: content,
                pushType: nil)
        } catch {
            print("Plugd: Live Activity failed: \(error)")
        }
    }

    /// Unplugged: leave a short "Unplugged at 64%" card on the Lock Screen, then let it go.
    static func endUnplugged(level: Double) {
        let state = ChargeMath.state(level: level, rate: nil, charging: false)
        for activity in Activity<ChargeAttributes>.activities where activity.activityState == .active {
            Task {
                await activity.end(ActivityContent(state: state, staleDate: nil),
                                   dismissalPolicy: .after(Date().addingTimeInterval(10 * 60)))
            }
        }
    }

    /// The theme is fixed when an activity starts, so a theme change ends it and starts a new one.
    static func restart(_ state: ChargeAttributes.ContentState) {
        let old = Activity<ChargeAttributes>.activities
        guard !old.isEmpty else { return }
        Task {
            for a in old { await a.end(nil, dismissalPolicy: .immediate) }
            startOrUpdate(state)
        }
    }

    static func endAll() {
        for activity in Activity<ChargeAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
