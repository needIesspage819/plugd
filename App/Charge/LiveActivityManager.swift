import ActivityKit
import Foundation

/// Starts, updates and ends the charge Live Activity.
@MainActor
enum LiveActivityManager {
    static var enabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    static var current: Activity<ChargeAttributes>? { Activity<ChargeAttributes>.activities.first }

    static func startOrUpdate(_ state: ChargeAttributes.ContentState) {
        let content = ActivityContent(state: state, staleDate: state.fullAt)
        if let activity = current {
            Task { await activity.update(content) }
            return
        }
        guard enabled else { return }
        do {
            _ = try Activity<ChargeAttributes>.request(
                attributes: ChargeAttributes(themeName: AppState.shared.theme.id),
                content: content,
                pushType: nil)
        } catch {
            print("Plugd: Live Activity failed: \(error)")
        }
    }

    static func endAll() {
        for activity in Activity<ChargeAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
