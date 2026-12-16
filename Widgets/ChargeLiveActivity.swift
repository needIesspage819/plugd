import ActivityKit
import SwiftUI
import WidgetKit

/// Lock Screen, Dynamic Island and StandBy view for charging.
/// The bar and the countdown run on their own, so they keep moving while Plugd is closed.
struct ChargeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChargeAttributes.self) { context in
            ChargeLockView(state: context.state)
                .padding(16)
                .activityBackgroundTint(Color.black.opacity(0.75))
                .activitySystemActionForegroundColor(PlugdTheme.glow)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(percent(context.state), systemImage: "bolt.fill")
                        .font(.headline)
                        .foregroundStyle(PlugdTheme.glow)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(state: context.state).font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    FillBar(state: context.state)
                }
            } compactLeading: {
                Image(systemName: "bolt.fill").foregroundStyle(PlugdTheme.glow)
            } compactTrailing: {
                Countdown(state: context.state).frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "bolt.fill").foregroundStyle(PlugdTheme.glow)
            }
        }
    }
}

private func percent(_ state: ChargeAttributes.ContentState) -> String {
    "\(Int((state.level * 100).rounded()))%"
}

struct ChargeLockView: View {
    let state: ChargeAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "bolt.fill").foregroundStyle(PlugdTheme.glow)
                Text("Plugd")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Text(state.speed)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PlugdTheme.glow)
            }
            FillBar(state: state)
            HStack {
                Text("\(percent(state)) at \(state.updatedAt, style: .time)")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                HStack(spacing: 4) {
                    Text("Full in").foregroundStyle(.white.opacity(0.7))
                    Countdown(state: state).foregroundStyle(.white)
                }
                .font(.caption.weight(.semibold))
            }
        }
    }
}

struct FillBar: View {
    let state: ChargeAttributes.ContentState
    var body: some View {
        ProgressView(timerInterval: state.fillStart...max(state.fullAt, state.fillStart.addingTimeInterval(1)),
                     countsDown: false) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .tint(PlugdTheme.glow)
    }
}

struct Countdown: View {
    let state: ChargeAttributes.ContentState
    var body: some View {
        Text(timerInterval: state.updatedAt...max(state.fullAt, state.updatedAt.addingTimeInterval(1)),
             countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}
