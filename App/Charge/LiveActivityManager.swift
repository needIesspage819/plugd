import ActivityKit
import Foundation

/// One charge card shared by foreground callbacks and charger Shortcuts in the app process.
@MainActor
enum LiveActivityManager {
    private typealias Card = Activity<ChargeAttributes>
    private typealias State = ChargeAttributes.ContentState

    private enum Desired {
        case charging(State, themeID: String, allowEarlyConnection: Bool)
        case unplugged(State)
        case off
    }

    private static var tail: Task<Void, Never>?
    private static var newest = UUID()
    // Retain a just-requested card even if ActivityKit's list hasn't caught up.
    private static var owned: Card?

    static var enabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    @discardableResult
    static func startOrUpdate(_ state: ChargeAttributes.ContentState, allowEarlyConnection: Bool = false) -> Task<Void, Never> {
        enqueue(.charging(state, themeID: AppState.shared.theme.id, allowEarlyConnection: allowEarlyConnection))
    }

    @discardableResult
    static func endUnplugged(level: Double?) -> Task<Void, Never> {
        guard let level else { return endAll() }
        return enqueue(.unplugged(ChargeMath.state(level: level, rate: nil, charging: false)))
    }

    @discardableResult
    static func endAll() -> Task<Void, Never> {
        enqueue(.off)
    }

    /// Update just the appearance of an existing card, without starting or replacing it.
    @discardableResult
    static func updateIcon(_: ChargeActivityIcon) -> Task<Void, Never> {
        let ticket = newest
        return serial {
            // A newer lifecycle request will use the latest chosen icon itself.
            guard newest == ticket, enabled, AppState.shared.liveActivity,
                  let current = runningCards().first(where: { $0.attributes.themeName == AppState.shared.theme.id }) else { return }
            let rendered = current.content
            let latestIcon = AppState.shared.chargeActivityIcon
            await current.update(ActivityContent(state: rendered.state.withIcon(latestIcon),
                                                 staleDate: rendered.staleDate,
                                                 relevanceScore: rendered.relevanceScore))
        }
    }

    private static func serial(_ apply: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        let before = tail
        let work = Task {
            await before?.value
            await apply()
        }
        tail = work
        return work
    }

    private static func enqueue(_ desired: Desired) -> Task<Void, Never> {
        let ticket = UUID()
        newest = ticket
        return serial {
            guard newest == ticket else { return }
            await reconcile(desired, ticket: ticket)
        }
    }

    private static func isRunning(_ card: Card) -> Bool {
        card.activityState == .active || card.activityState == .stale
    }

    private static func runningCards() -> [Card] {
        var running = Card.activities.filter(isRunning)
        if let owned, isRunning(owned), !running.contains(where: { $0.id == owned.id }) {
            running.append(owned)
        }
        return running
    }

    private static func canShowBattery(allowEarlyConnection: Bool) -> Bool {
        let battery = BatteryMonitor.shared
        return battery.hasReading && battery.hasKnownChargeState && (battery.isCharging || allowEarlyConnection)
    }

    private static func reconcile(_ desired: Desired, ticket: UUID) async {
        if case .charging(_, _, let early) = desired, enabled && AppState.shared.liveActivity,
           !canShowBattery(allowEarlyConnection: early) { return }
        let running = runningCards()
        let icon = AppState.shared.chargeActivityIcon
        let keep: Card?
        let finalContent: ActivityContent<State>?
        switch desired {
        case .charging(_, let themeID, _) where enabled && AppState.shared.liveActivity:
            keep = running.first { $0.attributes.themeName == themeID }
            finalContent = nil
        case .unplugged(let state):
            keep = nil
            finalContent = ActivityContent(state: state.withIcon(icon), staleDate: nil)
        default:
            keep = nil
            finalContent = nil
        }

        for card in running where card.id != keep?.id {
            // A retained ended card could sit above the next session on the Lock Screen.
            await card.end(finalContent, dismissalPolicy: .immediate)
            guard newest == ticket else { return }
        }
        owned = keep

        guard case .charging(let state, let themeID, let early) = desired, enabled, AppState.shared.liveActivity,
              canShowBattery(allowEarlyConnection: early) else { return }
        // Keep the existing "should be full" estimate when the app is asleep.
        let stale = state.fullAt > state.updatedAt ? state.fullAt : nil
        let content = ActivityContent(state: state.withIcon(AppState.shared.chargeActivityIcon), staleDate: stale)
        if let keep, isRunning(keep) {
            await keep.update(content)
        } else {
            do {
                owned = try Card.request(
                    attributes: ChargeAttributes(themeName: themeID),
                    content: content,
                    pushType: nil)
            } catch {
                print("Plugd: Live Activity failed: \(error)")
            }
        }
    }
}
