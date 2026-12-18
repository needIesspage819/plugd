// Run: swiftc -swift-version 6 -parse-as-library App/Live/LiveWriteWait.swift tools/test_live_write_wait.swift -o /tmp/test_live_write_wait && /tmp/test_live_write_wait

@main
struct TestLiveWriteWait {
    enum WriterFailure: Error { case stopped }

    @MainActor
    static func main() async throws {
        var checked = 0
        try await LiveWriteWait.ready(limit: .zero, isReady: { true }, checkWriter: { checked += 1 })
        precondition(checked == 1, "Check a ready writer before writing")

        do {
            try await LiveWriteWait.ready(limit: .zero, isReady: { true }, checkWriter: { throw WriterFailure.stopped })
            preconditionFailure("Writer error must win even if the input reports ready")
        } catch WriterFailure.stopped {}

        do {
            try await LiveWriteWait.ready(limit: .zero, isReady: { false }, checkWriter: {})
            preconditionFailure("A stalled writer must time out")
        } catch is LiveWriteWait.Timeout {}

        // Drive state changes by poll count, never by wall-clock sleeps in the test.
        var polls = 0
        var healthyChecks = 0
        try await LiveWriteWait.ready(limit: .seconds(10), isReady: {
            polls += 1
            return polls == 3
        }, checkWriter: { healthyChecks += 1 })
        precondition(polls == 3 && healthyChecks == 3, "Recovery must recheck the writer on every poll")

        polls = 0
        healthyChecks = 0
        do {
            try await LiveWriteWait.ready(limit: .seconds(10), isReady: {
                polls += 1
                return false
            }, checkWriter: {
                healthyChecks += 1
                if healthyChecks == 2 { throw WriterFailure.stopped }
            })
            preconditionFailure("Writer failure during backpressure must propagate")
        } catch WriterFailure.stopped {}
        precondition(polls == 1 && healthyChecks == 2, "Do not read a failed writer's readiness again")

        // The MainActor task cannot run until this parent suspends, so it starts already cancelled.
        let cancelledBeforeEntry = Task { @MainActor in
            try await LiveWriteWait.ready(limit: .zero, isReady: {
                preconditionFailure("Do not poll after cancellation")
            }, checkWriter: {
                preconditionFailure("Do not touch the writer after cancellation")
            })
        }
        cancelledBeforeEntry.cancel()
        do {
            try await cancelledBeforeEntry.value
            preconditionFailure("Cancellation must win before testing readiness")
        } catch is CancellationError {}

        let cancelledWithBackpressure = Task { @MainActor in
            var checks = 0
            try await LiveWriteWait.ready(limit: .seconds(10), isReady: {
                withUnsafeCurrentTask { $0?.cancel() }
                return false
            }, checkWriter: {
                checks += 1
                precondition(checks == 1, "Do not poll again after becoming cancelled")
            })
        }
        do {
            try await cancelledWithBackpressure.value
            preconditionFailure("Cancellation during backpressure must interrupt the wait")
        } catch is CancellationError {}

        print("Live writer: ready and delayed recovery pass; stopped writer propagates before/after waiting; timeout and cancellation pass.")
    }
}
