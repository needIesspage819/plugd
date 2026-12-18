// Run: swiftc -parse-as-library App/Themes/ApplyPhoto.swift tools/test_apply_photos.swift -o /tmp/test_apply_photos && /tmp/test_apply_photos
import Foundation

@main
struct TestApplyPhotos {
    enum WriteError: Error { case rejected }

    @MainActor
    static func main() async throws {
        let requested: [ApplyPhoto] = [.wallpaper, .objectLock, .liveLock]
        var attempts: [ApplyPhoto] = []
        var persisted: Set<ApplyPhoto> = []
        let first = await ApplyPhoto.save(requested, confirmed: []) { photo in
            attempts.append(photo)
            if photo != .objectLock { throw WriteError.rejected }
        } didSave: {
            persisted = $0
        }
        precondition(attempts == requested)
        precondition(first.confirmed == [.objectLock] && persisted == first.confirmed)
        precondition(first.failures.map(\.photo) == [.wallpaper, .liveLock])

        // Round-trip the saved successes to simulate resuming after a restart.
        let resumed = try JSONDecoder().decode(Set<ApplyPhoto>.self, from: JSONEncoder().encode(persisted))
        attempts = []
        let retry = await ApplyPhoto.save(requested, confirmed: resumed) { photo in
            attempts.append(photo)
        } didSave: {
            persisted = $0
        }
        precondition(attempts == [.wallpaper, .liveLock], "Don't save the object wallpapers twice")
        precondition(retry.confirmed == Set(requested) && persisted == retry.confirmed)
        precondition(retry.failures.isEmpty)
        precondition(!first.cancelled && !retry.cancelled)

        // Explicitly cancel before this MainActor closure can start.
        let cancelledBeforeWriting = Task { @MainActor in
            let stopped = await ApplyPhoto.save(requested, confirmed: [.wallpaper]) { _ in
                preconditionFailure("An already cancelled batch must not start a write")
            } didSave: { _ in
                preconditionFailure("Nothing new was saved")
            }
            precondition(stopped.cancelled && stopped.confirmed == [.wallpaper] && stopped.failures.isEmpty)
        }
        cancelledBeforeWriting.cancel()
        await cancelledBeforeWriting.value

        let cancelledDuringWrite = Task { @MainActor in
            var writes: [ApplyPhoto] = []
            var saved: Set<ApplyPhoto> = []
            let stopped = await ApplyPhoto.save(requested, confirmed: []) { photo in
                writes.append(photo)
                if photo == .objectLock {
                    withUnsafeCurrentTask { $0?.cancel() }
                    try Task.checkCancellation()
                }
            } didSave: { saved = $0 }
            precondition(stopped.cancelled && stopped.failures.isEmpty)
            precondition(writes == [.wallpaper, .objectLock], "Do not begin the next write after cancellation")
            precondition(stopped.confirmed == [.wallpaper] && saved == stopped.confirmed)
        }
        await cancelledDuringWrite.value

        let cancelledAfterCommit = Task { @MainActor in
            var saved: Set<ApplyPhoto> = []
            let stopped = await ApplyPhoto.save(requested, confirmed: []) { photo in
                precondition(photo == .wallpaper, "Completed write must be last after cancellation")
                // A Photos transaction may finish successfully as cancellation arrives.
                withUnsafeCurrentTask { $0?.cancel() }
            } didSave: { saved = $0 }
            precondition(stopped.cancelled && stopped.failures.isEmpty)
            precondition(stopped.confirmed == [.wallpaper] && saved == stopped.confirmed)
            return saved
        }
        let savedBeforeRetry = await cancelledAfterCommit.value
        attempts = []
        let retriedAfterCancel = await ApplyPhoto.save(requested, confirmed: savedBeforeRetry) { photo in
            attempts.append(photo)
        } didSave: { _ in }
        precondition(!retriedAfterCancel.cancelled && retriedAfterCancel.confirmed == Set(requested))
        precondition(attempts == [.objectLock, .liveLock], "Retry must not duplicate the committed wallpaper")

        let reportedCancellation = await ApplyPhoto.save(requested, confirmed: []) { photo in
            precondition(photo == .wallpaper, "A cancellation from a writer must halt the batch")
            throw CancellationError()
        } didSave: { _ in preconditionFailure("Nothing was saved") }
        precondition(reportedCancellation.cancelled && reportedCancellation.confirmed.isEmpty && reportedCancellation.failures.isEmpty)
        print("Apply Photos: preserve confirmed writes, stop on cancellation, and retry only what remains.")
    }
}
