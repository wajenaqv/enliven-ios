// Adds a key photo and its movie to Photos as one Live Photo. With iCloud Photos on, it reaches the
// iPhone by itself.
import Foundation
import Photos

public enum Library {
    /// Asks once (macOS shows its prompt in the name of the app that asks); true if allowed.
    public static func mayAdd() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        return status == .authorized || status == .limited
    }

    /// `denied` is the error thrown when Photos access is refused.
    public static func add(photo: URL, movie: URL, denied: @autoclosure () -> String) async throws {
        guard await mayAdd() else { throw Failure(denied()) }
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, fileURL: photo, options: nil)
                request.addResource(with: .pairedVideo, fileURL: movie, options: nil)
            }, completionHandler: { ok, error in
                if ok { done.resume() } else { done.resume(throwing: error ?? Failure("Photos didn't take the Live Photo")) }
            })
        }
    }
}
