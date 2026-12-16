import SwiftUI

/// First built-in theme. Later themes come from theme packs.
enum PlugdTheme {
    static let name = "Neon Volt"
    static let glow = Color(red: 1.0, green: 0.80, blue: 0.25)
    static let hot = Color(red: 1.0, green: 0.27, blue: 0.45)
    static let cool = Color(red: 0.36, green: 0.30, blue: 1.0)
    static let background = LinearGradient(colors: [Color(red: 0.05, green: 0.02, blue: 0.12), .black],
                                           startPoint: .top, endPoint: .bottom)
    static let fill = LinearGradient(colors: [hot, glow], startPoint: .bottomLeading, endPoint: .topTrailing)
}
