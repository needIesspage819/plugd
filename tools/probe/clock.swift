import SwiftUI
struct P: View {
    var body: some View {
        Text("x")._clockHandRotationEffect(.secondHand, in: TimeZone.current, anchor: .center)
    }
}
