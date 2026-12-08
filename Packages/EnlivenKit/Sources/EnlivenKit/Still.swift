// Writes the Live Photo's key photo: the picture the Lock Screen shows while the phone is locked and
// the Home Screen shows always. It carries the same content identifier as the movie (Apple's maker
// note key 17). It must show the same frame as the movie's key photo time; it may be larger.
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

public enum Still {
    /// From a picture you made yourself (`--still`), else rendered from the clip at the key photo's time.
    /// `warn` hears about a picture whose shape differs from the movie's.
    public static func write(_ clip: Clip, at time: CMTime, from picture: URL?, id: String, to base: URL,
                             warn: (String) -> Void = { _ in }) async throws -> URL {
        let image: CGImage
        if let picture {
            guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil),
                  let loaded = CGImageSourceCreateImageAtIndex(source, 0, nil)
            else { throw Failure("couldn't read \(picture.lastPathComponent)") }
            let movie = clip.size.width / clip.size.height
            let still = CGFloat(loaded.width) / CGFloat(loaded.height)
            if abs(still / movie - 1) > 0.01 {
                warn("\(picture.lastPathComponent) is \(loaded.width) × \(loaded.height), a different shape from the movie (\(Int(clip.size.width)) × \(Int(clip.size.height))); the Lock Screen may refuse the motion")
            }
            image = loaded
        } else {
            // At the input's own resolution (scaled to the movie's shape), sharper than the movie.
            let scale = max(1, min(clip.sourceSize.width / clip.size.width, clip.sourceSize.height / clip.size.height))
            let size = CGSize(width: even(clip.size.width * scale), height: even(clip.size.height * scale))
            let generator = AVAssetImageGenerator(asset: clip.composition)
            generator.videoComposition = clip.videoComposition(size)
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
            image = try await generator.image(at: time).image
        }
        for (type, ext) in [(UTType.heic, "heic"), (UTType.jpeg, "jpg")] {
            let url = base.appendingPathExtension(ext)
            if save(image, as: type, id: id, to: url) { return url }
        }
        throw Failure("couldn't write the key photo")
    }

    private static func save(_ image: CGImage, as type: UTType, id: String, to url: URL) -> Bool {
        try? FileManager.default.removeItem(at: url)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else { return false }
        let properties: [CFString: Any] = [
            kCGImagePropertyMakerAppleDictionary: ["17": id],
            kCGImageDestinationLossyCompressionQuality: 0.92,
        ]
        CGImageDestinationAddImage(dest, image, properties as CFDictionary)
        return CGImageDestinationFinalize(dest)
    }
}
