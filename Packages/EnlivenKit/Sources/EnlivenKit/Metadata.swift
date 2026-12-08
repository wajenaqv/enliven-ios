// The two timed-metadata tracks the iPhone Lock Screen needs before it will play a Live Photo as a
// wallpaper. Without them it says "Motion Not Available", even though Photos shows the Live Photo
// moving. Apple doesn't document them: the layout and the camera's reference values below were
// measured on a real iPhone by LivePaper (github.com/Yuyang16Z/LivePaper, MIT) and written down by
// Glitter Live (github.com/BuddhaNag12/glitter-live, MIT). See THIRD_PARTY_NOTICES.md.
import CoreMedia
import Foundation

enum LiveMetadata {
    static let infoKey = "com.apple.quicktime.live-photo-info"
    // The doubled prefix is what the camera writes.
    static let infoDataType = "com.apple.quicktime.com.apple.quicktime.live-photo-info"
    static let stillTimeKey = "com.apple.quicktime.still-image-time"
    static let stillTransformKey = "com.apple.quicktime.live-photo-still-image-transform"

    // QuickTime's well-known data types
    static let rawType: UInt32 = 0
    static let int8Type: UInt32 = 0x41
    static let float64MatrixType: UInt32 = 0x53

    /// `live-photo-info`: one sample for every frame of the video.
    static func infoFormat() throws -> CMFormatDescription {
        var dims = Data()
        dims.appendBig(cameraSize.width)
        dims.appendBig(cameraSize.height)
        let setup = atom("cfgv", cameraSetup) + atom("dims", dims)
        let key = keyName(infoKey)
            + atom("dtyp", namedType(infoDataType))
            + atom("setu", setup)
            + atom("ctps", atom("dtyp", wellKnown(rawType)))
        return try format(keys: atom(id: 1, key))
    }

    /// `still-image-time` and `live-photo-still-image-transform`: one sample, at the key photo's frame.
    static func stillFormat() throws -> CMFormatDescription {
        let time = keyName(stillTimeKey) + atom("dtyp", wellKnown(int8Type))
        let transform = keyName(stillTransformKey) + atom("dtyp", wellKnown(float64MatrixType))
        return try format(keys: atom(id: 1, time) + atom(id: 2, transform))
    }

    static func infoSample(_ format: CMFormatDescription, at time: CMTime, lasting duration: CMTime) throws -> CMSampleBuffer {
        try sample(atom(id: 1, cameraInfo), format: format, at: time, lasting: duration)
    }

    /// still-image-time = -1, and an identity transform.
    static func stillSample(_ format: CMFormatDescription, at time: CMTime) throws -> CMSampleBuffer {
        var identity = Data()
        for v in [1.0, 0, 0, 0, 1.0, 0, 0, 0, 1.0] { identity.appendBig(v) }
        let payload = atom(id: 1, Data([0xFF])) + atom(id: 2, identity)
        return try sample(payload, format: format, at: time, lasting: CMTime(value: 1, timescale: 600))
    }

    // MARK: QuickTime boxes

    /// [size: UInt32][type: 4 characters][payload]
    static func atom(_ type: String, _ payload: Data) -> Data {
        var d = Data()
        d.appendBig(UInt32(8 + payload.count))
        d.append(Data(type.utf8))
        d.append(payload)
        return d
    }

    /// Key tables and metadata samples put a local key number where the type would be.
    static func atom(id: UInt32, _ payload: Data) -> Data {
        var d = Data()
        d.appendBig(UInt32(8 + payload.count))
        d.appendBig(id)
        d.append(payload)
        return d
    }

    static func keyName(_ key: String) -> Data {
        atom("keyd", Data("mdta".utf8) + Data(key.utf8))
    }

    static func wellKnown(_ type: UInt32) -> Data {
        var d = Data()
        d.appendBig(UInt32(0))
        d.appendBig(type)
        return d
    }

    static func namedType(_ name: String) -> Data {
        var d = Data()
        d.appendBig(UInt32(1))
        d.append(Data(name.utf8))
        return d
    }

    /// A `mebx` sample description: 6 reserved bytes, data reference index 1, then the key table.
    static func format(keys: Data) throws -> CMFormatDescription {
        var body = Data(count: 6)
        body.appendBig(UInt16(1))
        body.append(atom("keys", keys))
        let data = atom("mebx", body)
        var out: CMFormatDescription?
        let status = data.withUnsafeBytes { raw in
            CMMetadataFormatDescriptionCreateFromBigEndianMetadataDescriptionData(
                allocator: kCFAllocatorDefault,
                bigEndianMetadataDescriptionData: raw.bindMemory(to: UInt8.self).baseAddress!,
                size: data.count,
                flavor: nil,
                formatDescriptionOut: &out
            )
        }
        guard status == noErr, let out else { throw Failure("couldn't describe the Live Photo metadata (\(status))") }
        return out
    }

    static func sample(_ bytes: Data, format: CMFormatDescription, at time: CMTime, lasting duration: CMTime) throws -> CMSampleBuffer {
        var block: CMBlockBuffer?
        var status = CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: bytes.count,
            blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0,
            dataLength: bytes.count, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block
        )
        guard status == noErr, let block else { throw Failure("couldn't make a metadata sample (\(status))") }
        status = bytes.withUnsafeBytes {
            CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: bytes.count)
        }
        guard status == noErr else { throw Failure("couldn't fill a metadata sample (\(status))") }
        var timing = CMSampleTimingInfo(duration: duration, presentationTimeStamp: time, decodeTimeStamp: .invalid)
        var size = bytes.count
        var out: CMSampleBuffer?
        status = CMSampleBufferCreateReady(
            allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format,
            sampleCount: 1, sampleTimingEntryCount: 1, sampleTimingArray: &timing,
            sampleSizeEntryCount: 1, sampleSizeArray: &size, sampleBufferOut: &out
        )
        guard status == noErr, let out else { throw Failure("couldn't make a metadata sample (\(status))") }
        return out
    }

    // MARK: The camera's reference values (LivePaper's measurements, kept byte for byte:
    // iOS rejects files whose values differ from the camera's)

    /// The camera's own capture size, whatever the video's real size.
    static let cameraSize = (width: UInt32(1920), height: UInt32(1440))

    /// A binary plist naming iPhone OS 17.0 (21A5277h) and the capture frameworks' versions.
    static let cameraSetup = Data(hex:
        "62706c6973743030d301020304050c5f10214c69766550686f746f4d65746164" +
        "61746153657475704461746156657273696f6e5d53797374656d56657273696f" +
        "6e5f10114672616d65776f726b56657273696f6e731001d3060708090a0b5f10" +
        "1350726f647563744275696c6456657273696f6e5b50726f647563744e616d65" +
        "5e50726f6475637456657273696f6e583231413532373768596950686f6e6520" +
        "4f535431372e30d40d0e0f10111213145a436f72654d6f74696f6e5d434d4361" +
        "7074757265436f72655e483130495350536572766963657359436f72654d6564" +
        "696158323836382e302e32573434362e352e335432302e325e333034352e3639" +
        "2e322e31312e340008000f0033004100550057005e00740080008f009800a200" +
        "a700b000bb00c900d800e200eb00f300f8000000000000020100000000000000" +
        "1500000000000000000000000000000107")

    /// One camera-info record, repeated in every frame as the camera does.
    static let cameraInfo = Data(hex:
        "03000000bdc36d3ce3b5eb6d800000007b80ad425a2d64410a08cb3e7feea6bd" +
        "79e9f63f000080400400ff000000000000000000000000000000000000000000" +
        "07000000525e873ee66e52bf1b2a6ac4d37862bf761ed23dde3f8ec313f52f39" +
        "b2f04439ff309dbf1a17f1ed1b070000206796ed1b0700000000000000000000" +
        "0000000000000000")
}

extension Data {
    init(hex: String) {
        var bytes: [UInt8] = []
        var i = hex.startIndex
        while i < hex.endIndex {
            let j = hex.index(i, offsetBy: 2)
            bytes.append(UInt8(hex[i..<j], radix: 16)!)
            i = j
        }
        self.init(bytes)
    }

    mutating func appendBig(_ v: UInt32) { Swift.withUnsafeBytes(of: v.bigEndian) { append(contentsOf: $0) } }
    mutating func appendBig(_ v: UInt16) { Swift.withUnsafeBytes(of: v.bigEndian) { append(contentsOf: $0) } }
    mutating func appendBig(_ v: Double) { Swift.withUnsafeBytes(of: v.bitPattern.bigEndian) { append(contentsOf: $0) } }
}
