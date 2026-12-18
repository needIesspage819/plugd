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

        print("Live writer: ready returns, stopped writer propagates failure, backpressure times out.")
    }
}
