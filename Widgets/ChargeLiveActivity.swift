import SwiftUI
import WidgetKit
import ActivityKit

// MARK: - Live Activity

struct ChargeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChargeAttributes.self) { ctx in
            let t = ThemeLibrary.theme(id: ctx.attributes.themeName).forcedDark
            ChargeLockFace(theme: t, state: ctx.state)
                .activityBackgroundTint(Color.black.opacity(0.72))
                .activitySystemActionForegroundColor(t.accent)
        } dynamicIsland: { ctx in
            let t = ThemeLibrary.theme(id: ctx.attributes.themeName).forcedDark
            let s = ctx.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        ChargeIslandIcon(theme: t).frame(width: 34, height: 34)
                        Text("\(Int((s.level * 100).rounded()))%")
                            .font(.title3.weight(.heavy)).monospacedDigit().foregroundStyle(t.accent)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: s.updatedAt...max(s.fullAt, s.updatedAt.addingTimeInterval(1)), countsDown: true)
                        .font(.title3.weight(.bold)).monospacedDigit().multilineTextAlignment(.trailing)
                        .frame(maxWidth: 90)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(timerInterval: s.fillStart...max(s.fullAt, s.fillStart.addingTimeInterval(1)), countsDown: false) {
                        EmptyView()
                    } currentValueLabel: { EmptyView() }
                        .tint(t.accent)
                }
            } compactLeading: {
                ChargeIslandIcon(theme: t).frame(width: 22, height: 22)
            } compactTrailing: {
                Text("\(Int((s.level * 100).rounded()))%").font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(t.accent)
            } minimal: {
                ProgressView(timerInterval: s.fillStart...max(s.fullAt, s.fillStart.addingTimeInterval(1)), countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    Image(systemName: "bolt.fill").font(.system(size: 9, weight: .bold))
                }
                .progressViewStyle(.circular).tint(t.accent)
            }
            .widgetURL(URL(string: "plugd://charge"))
        }
    }
}
