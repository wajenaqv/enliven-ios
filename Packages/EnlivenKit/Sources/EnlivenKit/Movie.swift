// Writes the Live Photo's movie: 8-bit HEVC (the Lock Screen rejects H.264), the content identifier
// that pairs it with the key photo, a live-photo-info sample for every frame, and a still-image-time
// sample at the key photo's frame.
import AVFoundation
import VideoToolbox

public enum Movie {
    /// Returns the key photo's time in the movie.
    public static func write(_ clip: Clip, keyFrame: Int, id: String, to url: URL) async throws -> CMTime {
        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        writer.metadata = [contentIdentifier(id)]

        let bt709: [String: Any] = [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ]
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: Int(clip.size.width),
            AVVideoHeightKey: Int(clip.size.height),
            AVVideoColorPropertiesKey: bt709,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 16_000_000,
                AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main_AutoLevel as String,
                AVVideoExpectedSourceFrameRateKey: Clip.fps,
                AVVideoMaxKeyFrameIntervalKey: Clip.fps,
                AVVideoAllowFrameReorderingKey: false,
            ],
        ])
        let pixels = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: nil)
        let infoFormat = try LiveMetadata.infoFormat()
        let stillFormat = try LiveMetadata.stillFormat()
        let info = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: infoFormat)
        let still = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: stillFormat)
        for input in [video, info, still] {
            input.expectsMediaDataInRealTime = false
            guard writer.canAdd(input) else { throw Failure("couldn't set up the movie writer") }
            writer.add(input)
        }
        guard writer.startWriting() else { throw Failure("couldn't start the movie: \(writer.error?.localizedDescription ?? "unknown")") }
        writer.startSession(atSourceTime: .zero)

        // In 600ths of a second, like the camera: in the video's own timescale the writer drops the
        // empty edit that delays this sample, so it would land at 0 s, which the Lock Screen refuses.
        let keyTime = CMTimeConvertScale(CMTime(value: CMTimeValue(keyFrame), timescale: Clip.fps), timescale: 600, method: .roundHalfAwayFromZero)
        guard still.append(try LiveMetadata.stillSample(stillFormat, at: keyTime)) else {
            throw Failure("couldn't write the key photo's time: \(writer.error?.localizedDescription ?? "unknown")")
        }
        still.markAsFinished()

        let reader = try AVAssetReader(asset: clip.composition)
        let output = AVAssetReaderVideoCompositionOutput(
            videoTracks: [clip.track],
            videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]
        )
        output.videoComposition = clip.videoComposition(clip.size)
        guard reader.canAdd(output) else { throw Failure("couldn't read the video") }
        reader.add(output)
        guard reader.startReading() else { throw Failure("couldn't read the video: \(reader.error?.localizedDescription ?? "unknown")") }

        var written = 0
        while let sample = output.copyNextSampleBuffer() {
            guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
            let time = CMSampleBufferGetPresentationTimeStamp(sample)
            wait(for: video)
            guard pixels.append(buffer, withPresentationTime: time) else {
                throw Failure("couldn't write frame \(written): \(writer.error?.localizedDescription ?? "unknown")")
            }
            wait(for: info)
            guard info.append(try LiveMetadata.infoSample(infoFormat, at: time, lasting: Clip.frame)) else {
                throw Failure("couldn't write frame \(written)'s metadata: \(writer.error?.localizedDescription ?? "unknown")")
            }
            written += 1
        }
        if reader.status == .failed { throw Failure("couldn't read the video: \(reader.error?.localizedDescription ?? "unknown")") }
        guard written > keyFrame else { throw Failure("the video gave \(written) frames, fewer than the key photo needs") }

        video.markAsFinished()
        info.markAsFinished()
        await withCheckedContinuation { done in writer.finishWriting { done.resume() } }
        guard writer.status == .completed else { throw Failure("couldn't finish the movie: \(writer.error?.localizedDescription ?? "unknown")") }
        return keyTime
    }

    /// Not real time: the writer takes frames as fast as it can encode them.
    private static func wait(for input: AVAssetWriterInput) {
        while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
    }

    private static func contentIdentifier(_ id: String) -> AVMetadataItem {
        let item = AVMutableMetadataItem()
        item.identifier = .quickTimeMetadataContentIdentifier
        item.dataType = kCMMetadataBaseDataType_UTF8 as String
        item.value = id as NSString
        return item
    }
}
