import SwiftUI
import WidgetKit

@main
struct PlugdWidgetBundle: WidgetBundle {
    var body: some Widget {
        BatteryWidget()
        ChargeLiveActivity()
    }
}
