// The Make tab's state: one picked video, the stretch of it that becomes the clip, the key photo's
// time, and turning it into a Live Photo in the library.
import AVFoundation
import EnlivenKit
import Foundation
import PhotosUI
import SwiftUI

/// A video handed over by the Photos picker or Files, copied somewhere we may keep it.
struct PickedMovie: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { SentTransferredFile($0.url) } importing: { received in
            Self(url: try Workspace.keep(received.file))
        }
    }
}

enum Workspace {
    /// A fresh folder in the app's temporary space.
    static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Copies a file the system lends us (it may vanish) into our own folder, keeping its name.
    static func keep(_ file: URL) throws -> URL {
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        let dest = try folder().appendingPathComponent(file.lastPathComponent)
        try FileManager.default.copyItem(at: file, to: dest)
        return dest
    }
}

@MainActor
final class Maker: ObservableObject {
    enum State: Equatable {
        case empty, loading, ready, working(String), done(ok: Bool, summary: String, lines: [String]), failed(String)
    }

    @Published var state: State = .empty
    @Published private(set) var video: URL?
    @Published private(set) var videoSeconds = 0.0
    /// Width over height, upright
    @Published private(set) var aspect: CGFloat = 9 / 16
    @Published var start = 0.0 { didSet { if key.map({ $0 > lastFrameSeconds }) == true { key = nil }; seek() } }
    /// Seconds into the clip; nil for its last frame
    @Published var key: Double? { didSet { seek() } }
    let player = AVPlayer()

    var canMove: Bool { videoSeconds > Clip.maxSeconds }
    var maxStart: Double { max(0, videoSeconds - 0.6) }
    var length: Double { min(Clip.maxSeconds, max(0, videoSeconds - start)) }
    var frames: Int { Int((length * Double(Clip.fps)).rounded(.down)) }
    var lastFrameSeconds: Double { Double(max(0, frames - 1)) / Double(Clip.fps) }
    /// The Lock Screen refuses a key photo in the first half second.
    var minKey: Double { min(0.5, lastFrameSeconds) }
    var keySeconds: Double {
        get { min(max(key ?? lastFrameSeconds, minKey), lastFrameSeconds) }
        set { key = abs(newValue - lastFrameSeconds) < 0.5 / Double(Clip.fps) ? nil : newValue }
    }
    var isWorking: Bool { if case .working = state { true } else { false } }

    func pick(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        state = .loading
        do {
            guard let movie = try await item.loadTransferable(type: PickedMovie.self) else { throw Failure("That isn't a video.") }
            await open(movie.url)
        } catch {
            state = .failed("Couldn't open that video. \(error.localizedDescription)")
        }
    }

    func open(_ url: URL) async {
        state = .loading
        do {
            let asset = AVURLAsset(url: url)
            videoSeconds = try await asset.load(.duration).seconds
            guard videoSeconds >= 0.6 else { throw Failure("The video is too short: it needs at least 0.6 s.") }
            if let track = try await asset.loadTracks(withMediaType: .video).first {
                let (size, transform) = try await track.load(.naturalSize, .preferredTransform)
                let upright = CGRect(origin: .zero, size: size).applying(transform)
                if upright.height != 0 { aspect = abs(upright.width / upright.height) }
            }
            video = url
            start = 0
            key = nil
            player.replaceCurrentItem(with: AVPlayerItem(url: url))
            seek()
            state = .ready
        } catch {
            state = .failed("\(error)")
        }
    }

    /// Shows the key photo's frame.
    func seek() {
        player.pause()
        player.seek(to: CMTime(seconds: start + keySeconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    /// Plays the clip once, then comes back to the key photo, like the Lock Screen.
    func playClip() {
        let from = CMTime(seconds: start, preferredTimescale: 600)
        player.currentItem?.forwardPlaybackEndTime = CMTime(seconds: start + length, preferredTimescale: 600)
        player.seek(to: from, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor in self?.player.play() }
        }
    }

    func make() async {
        guard let video else { return }
        state = .working("Making the Live Photo…")
        do {
            let live = try await LivePhoto.make(video: video, key: keySeconds, from: start, length: length, folder: try Workspace.folder())
            state = .working("Checking it…")
            let report = await Inspect.report(movie: live.movie, photo: live.photo)
            state = .working("Adding to Photos…")
            try await Library.add(photo: live.photo, movie: live.movie,
                                  denied: "Enliven may not add to Photos. Allow it in Settings → Apps → Enliven → Photos.")
            state = .done(ok: report.ok, summary: report.ok ? "Added to Photos as a Live Photo." : report.summary,
                          lines: report.lines.filter { $0.kind == .fail }.map(\.text))
        } catch {
            state = .failed("\(error)")
        }
    }
}
