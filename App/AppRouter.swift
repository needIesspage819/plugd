import Foundation
import Combine

/// Lets Shortcuts, links and the app itself open the charging screen.
@MainActor
final class AppRouter: ObservableObject {
    static let shared = AppRouter()
    @Published var showCharging = false
}
