import Foundation

/// Bound encoder backpressure without ever appending to a stopped writer.
enum LiveWriteWait {
    struct Timeout: LocalizedError {
        var errorDescription: String? { "The video writer stopped responding. Try exporting again." }
    }

    @MainActor
    static func ready(
        limit: Duration = .seconds(10),
        isReady: @MainActor () -> Bool, checkWriter: @MainActor () throws -> Void
    ) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: limit)
        while true {
            try Task.checkCancellation()
            try checkWriter()
            if isReady() { return }
            guard clock.now < deadline else { throw Timeout() }
            try await Task.sleep(for: .milliseconds(5))
        }
    }
}
