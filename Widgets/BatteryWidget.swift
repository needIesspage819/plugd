import SwiftUI
import UIKit
import WidgetKit

struct BatteryEntry: TimelineEntry {
    let date: Date
    /// nil when iOS doesn't give the widget a reading.
    let level: Double?
    let charging: Bool
}

struct BatteryProvider: TimelineProvider {
    func placeholder(in context: Context) -> BatteryEntry {
        BatteryEntry(date: Date(), level: 0.72, charging: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (BatteryEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : read())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BatteryEntry>) -> Void) {
        completion(Timeline(entries: [read()], policy: .after(Date().addingTimeInterval(15 * 60))))
    }

    private func read() -> BatteryEntry {
        let device = UIDevice.current
        device.isBatteryMonitoringEnabled = true
        let raw = device.batteryLevel
        let charging = device.batteryState == .charging || device.batteryState == .full
        return BatteryEntry(date: Date(), level: raw >= 0 ? Double(raw) : nil, charging: charging)
    }
}

struct BatteryWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BatteryEntry

    private var percent: String {
        guard let level = entry.level else { return "--" }
        return "\(Int((level * 100).rounded()))%"
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.level ?? 0) {
                Image(systemName: entry.charging ? "bolt.fill" : "battery.100")
            } currentValueLabel: {
                Text(entry.level.map { "\(Int(($0 * 100).rounded()))" } ?? "--")
            }
            .gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Label(percent, systemImage: entry.charging ? "bolt.fill" : "battery.100")
                    .font(.headline)
                ProgressView(value: entry.level ?? 0)
            }
        case .accessoryInline:
            Label(percent, systemImage: entry.charging ? "bolt.fill" : "battery.100")
        default:
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: entry.level ?? 0)
                    .stroke(PlugdTheme.fill, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    if entry.charging {
                        Image(systemName: "bolt.fill").foregroundStyle(PlugdTheme.glow)
                    }
                    Text(percent)
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
            .padding(6)
        }
    }
}

struct BatteryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PlugdBattery", provider: BatteryProvider()) { entry in
            BatteryWidgetView(entry: entry)
                .containerBackground(for: .widget) { PlugdTheme.background }
        }
        .configurationDisplayName("Plugd Battery")
        .description("Battery ring in your Plugd theme.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
