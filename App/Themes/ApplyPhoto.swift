import Foundation

/// The photos setup asked for. Write attempts are only confirmed after the exporter returns.
enum ApplyPhoto: String, Codable, Hashable {
    case wallpaper, objectLock, liveLock

    var title: String {
        switch self {
        case .wallpaper: return "the wallpaper"
        case .objectLock: return "the floating object Lock Screen"
        case .liveLock: return "the live Lock Screen"
        }
    }

    @MainActor
    static func save(
        _ requested: [Self], confirmed initial: Set<Self>,
        write: @MainActor (Self) async throws -> Void, didSave: @MainActor (Set<Self>) -> Void
    ) async -> (confirmed: Set<Self>, failures: [(photo: Self, message: String)], cancelled: Bool) {
        var confirmed = initial
        var failures: [(photo: Self, message: String)] = []
        for photo in requested where !confirmed.contains(photo) {
            do {
                try Task.checkCancellation()
                try await write(photo)
                // A completed write is real even if cancellation arrived while it was in flight.
                confirmed.insert(photo)
                didSave(confirmed)
            } catch is CancellationError {
                return (confirmed, failures, true)
            } catch {
                failures.append((photo, error.localizedDescription))
            }
        }
        return (confirmed, failures, Task.isCancelled)
    }
}
