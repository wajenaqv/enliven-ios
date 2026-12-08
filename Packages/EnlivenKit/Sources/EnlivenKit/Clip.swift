// The stretch of the input video that becomes the Live Photo: trimmed, turned upright and scaled
// so its long side is at most 1920 px (the Lock Screen's limit), at 30 frames a second.
import AVFoundation

public struct Failure: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

public struct Clip {
    /// The Lock Screen won't play a longer movie, or one with a longer side.
    public static let maxSeconds = 5.0
    public static let maxSide: CGFloat = 1920
    public static let fps: Int32 = 30
    public static let frame = CMTime(value: 1, timescale: fps)

    public let composition: AVMutableComposition
    public let track: AVMutableCompositionTrack
    public let duration: CMTime
    /// The movie's size, even numbers
    public let size: CGSize
    /// The input's upright size, for a sharper key photo
    public let sourceSize: CGSize
    private let transform: CGAffineTransform
    private let upright: CGRect

    public var frames: Int { Int((duration.seconds * Double(Clip.fps)).rounded(.down)) }

    public static func load(_ url: URL, from start: Double, length: Double?) async throws -> Clip {
        let asset = AVURLAsset(url: url)
        guard let source = try await asset.loadTracks(withMediaType: .video).first else {
            throw Failure("\(url.lastPathComponent) has no video")
        }
        let (natural, preferred, whole) = try await source.load(.naturalSize, .preferredTransform, .timeRange)
        let startTime = CMTime(seconds: start, preferredTimescale: 600)
        let available = whole.duration.seconds - start
        guard available > 0 else { throw Failure("--from \(start) is past the end of the video (\(fmt(whole.duration.seconds)) s)") }
        let seconds = length ?? min(available, maxSeconds)
        guard seconds <= maxSeconds + 0.001 else {
            throw Failure("the clip is \(fmt(seconds)) s; the Lock Screen plays at most \(Int(maxSeconds)) s. Pick a stretch with --from and --length.")
        }
        guard seconds <= available + 0.001 else { throw Failure("--length \(seconds) runs past the end of the video") }
        guard seconds >= 0.6 else { throw Failure("the clip is too short: give it at least 0.6 s") }
        let range = CMTimeRange(start: whole.start + startTime, duration: CMTime(seconds: seconds, preferredTimescale: 600))

        let composition = AVMutableComposition()
        guard let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw Failure("couldn't read the video track")
        }
        try track.insertTimeRange(range, of: source, at: .zero)

        let upright = CGRect(origin: .zero, size: natural).applying(preferred)
        let w = abs(upright.width), h = abs(upright.height)
        let scale = min(1, maxSide / max(w, h))
        let size = CGSize(width: even(w * scale), height: even(h * scale))
        return Clip(composition: composition, track: track, duration: range.duration, size: size,
                    sourceSize: CGSize(width: w, height: h), transform: preferred, upright: upright)
    }

    /// Draws the clip upright, filling `renderSize`.
    public func videoComposition(_ renderSize: CGSize) -> AVMutableVideoComposition {
        let fit = transform
            .concatenating(CGAffineTransform(translationX: -upright.minX, y: -upright.minY))
            .concatenating(CGAffineTransform(scaleX: renderSize.width / abs(upright.width), y: renderSize.height / abs(upright.height)))
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        layer.setTransform(fit, at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
        instruction.layerInstructions = [layer]
        let vc = AVMutableVideoComposition()
        vc.renderSize = renderSize
        vc.frameDuration = Clip.frame
        vc.instructions = [instruction]
        vc.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
        vc.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
        vc.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
        return vc
    }

    /// The key photo's frame: the one asked for, else the middle; never in the first 0.5 s (the Lock
    /// Screen refuses a key photo up to about 0.33 s in) and never past the last frame.
    public func keyFrame(at seconds: Double?) -> Int {
        let last = frames - 1
        let wanted = seconds.map { Int(($0 * Double(Clip.fps)).rounded()) } ?? frames / 2
        return max(min(Int(0.5 * Double(Clip.fps)), last), min(wanted, last))
    }
}

public func even(_ v: CGFloat) -> CGFloat { max(2, (v / 2).rounded(.down) * 2) }
public func fmt(_ v: Double) -> String { String(format: "%.2f", v) }
