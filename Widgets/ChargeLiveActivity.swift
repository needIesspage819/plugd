import SwiftUI
import WidgetKit
import ActivityKit

// MARK: - Live Activity
// Charge worker's file: Lock Screen + Dynamic Island. Faces live in Shared/ChargeLiveFaces.swift.
// iOS only redraws this when Plugd sends an update, so the countdown and bar use timer views
// that tick by themselves; the % is the last value Plugd saw.

struct ChargeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChargeAttributes.self) { ctx in
            let t = ThemeLibrary.theme(id: ctx.attributes.themeName).forcedDark
            ChargeLockFace(theme: t, state: ctx.state, stale: ctx.isStale)
                .activityBackgroundTint(Color.black.opacity(0.72))
                .activitySystemActionForegroundColor(t.accent)
        } dynamicIsland: { ctx in
            let t = ThemeLibrary.theme(id: ctx.attributes.themeName).forcedDark
            let s = ctx.state
            let phase = s.phase(stale: ctx.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        ChargeIslandIcon(theme: t).frame(width: 36, height: 36)
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text("\(s.percent)").font(.system(size: 34, weight: .heavy, design: t.fontDesign))
                            Text("%").font(.system(size: 18, weight: .bold, design: t.fontDesign)).opacity(0.8)
                        }
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    ChargeLiveStatus(theme: t, state: s, phase: phase, size: 24)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ChargeLiveBar(theme: t, state: s, phase: phase, height: 6)
                        .padding(.horizontal, 6).padding(.top, 6)
                }
            } compactLeading: {
                HStack(spacing: 3) {
                    Image(systemName: phase == .unplugged ? "bolt.slash.fill" : "bolt.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(t.accent)
                    Text("\(s.percent)%")
                        .font(.system(size: 14, weight: .bold, design: t.fontDesign))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
            } compactTrailing: {
                switch phase {
                case .charging:
                    Text(timerInterval: s.countdown, countsDown: true)
                        .font(.system(size: 14, weight: .semibold, design: t.fontDesign))
                        .monospacedDigit()
                        .foregroundStyle(t.accent)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 52, alignment: .trailing)
                case .full, .likelyFull:
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(t.accent)
                case .unplugged:
                    Image(systemName: "powerplug.portrait").foregroundStyle(.white.opacity(0.7))
                }
            } minimal: {
                if phase == .charging {
                    ProgressView(timerInterval: s.fill, countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        Image(systemName: "bolt.fill").font(.system(size: 9, weight: .bold))
                    }
                    .progressViewStyle(.circular).tint(t.accent)
                } else {
                    Text("\(s.percent)")
                        .font(.system(size: 12, weight: .bold, design: t.fontDesign))
                        .monospacedDigit()
                        .foregroundStyle(phase == .unplugged ? Color.white : t.accent)
                }
            }
            .keylineTint(t.accent)
            .widgetURL(URL(string: "plugd://charge"))
        }
    }
}
