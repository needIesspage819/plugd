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
        print("Apply Photos: failures are not confirmed; partial success survives restart; retry only saves missing items.")
    }
}
