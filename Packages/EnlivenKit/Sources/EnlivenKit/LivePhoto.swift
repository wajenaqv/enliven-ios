// The whole conversion, as the CLI and the app both run it: trim the video into a clip, write the
// movie with its Live Photo metadata, then the key photo carrying the same content identifier.
import AVFoundation
import Foundation

public struct LivePhoto: Sendable {
    public let movie: URL
    public let photo: URL
    /// The key photo's time in the movie
    public let keyTime: CMTime
    public let size: CGSize
    public let duration: Double

    /// Writes `<video name>-live.mov` and `-live.heic` (or `.jpg`) into `folder`.
    /// - Parameters:
    ///   - still: the key photo picture to use instead of a frame from the video
    ///   - key: seconds into the clip for the key photo; nil for the middle
    ///   - warn: hears about things that may stop the Lock Screen playing it
    public static func make(video: URL, still: URL? = nil, key: Double? = nil, from: Double = 0, length: Double? = nil,
                            folder: URL, warn: (String) -> Void = { _ in }) async throws -> LivePhoto {
        let clip = try await Clip.load(video, from: from, length: length)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let base = folder.appendingPathComponent(video.deletingPathExtension().lastPathComponent + "-live")
        let id = UUID().uuidString
        let frame = clip.keyFrame(at: key)
        if let key, abs(Double(frame) / Double(Clip.fps) - key) > 0.02 {
            warn("key photo moved to \(fmt(Double(frame) / Double(Clip.fps))) s (it can't be in the first 0.5 s or past the end)")
        }
        let movie = base.appendingPathExtension("mov")
        let keyTime = try await Movie.write(clip, keyFrame: frame, id: id, to: movie)
        let photo = try await Still.write(clip, at: keyTime, from: still, id: id, to: base, warn: warn)
        return LivePhoto(movie: movie, photo: photo, keyTime: keyTime, size: clip.size, duration: clip.duration.seconds)
    }
}
