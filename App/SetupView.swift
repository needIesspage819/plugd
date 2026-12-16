import SwiftUI

/// Step cards for the taps iOS makes the user do.
struct SetupView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Charging screen on plug-in") {
                    Step(n: 1, text: "Open the Shortcuts app, tap Automation, then the + button.")
                    Step(n: 2, text: "Pick Charger, choose Is Connected, and set it to Run Immediately.")
                    Step(n: 3, text: "Add the action Show Charging Screen (Plugd). Tap Done.")
                    Step(n: 4, text: "Plug in. Plugd opens, shows the animation and puts charge info on your Lock Screen.")
                }
                Section("Live Activity") {
                    Step(n: 1, text: "Settings, Plugd: make sure Live Activities is on.")
                    Step(n: 2, text: "The Lock Screen bar and countdown keep moving on their own. Opening Plugd makes the estimate more exact.")
                }
                Section("Widgets") {
                    Step(n: 1, text: "Hold the Home Screen or Lock Screen, tap Edit, then Add Widget, and pick Plugd.")
                }
                Section("Re-sign every 7 days") {
                    Step(n: 1, text: "Free Apple ID apps stop after 7 days. In Sideloadly, turn on auto-refresh, or install the newest Plugd again.")
                }
            }
            .navigationTitle("Setup")
        }
    }
}

private struct Step: View {
    let n: Int
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.headline)
                .frame(width: 26, height: 26)
                .background(PlugdTheme.fill, in: Circle())
                .foregroundStyle(.black)
            Text(text)
        }
        .padding(.vertical, 4)
    }
}
