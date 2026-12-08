// Join: a Live Photo that arrived as two files (a photo and a movie, from a PC, Google Drive, a
// download from iCloud.com, or the Mac's `enliven --no-import`) goes back into Photos as one.
import EnlivenKit
import SwiftUI
import UniformTypeIdentifiers

struct JoinView: View {
    @State private var importing = false
    @State private var message: (ok: Bool, text: String)?
    @State private var working = false

    var body: some View {
        NavigationStack {
            ZStack {
                Backdrop()
                VStack(spacing: 22) {
                    Spacer()
                    HStack(spacing: -18) {
                        tile("photo", tint: Theme.soft).rotationEffect(.degrees(-8))
                        tile("film", tint: Theme.accent).rotationEffect(.degrees(8)).offset(y: 10)
                    }
                    .padding(.bottom, 28)
                    VStack(spacing: 10) {
                        Text("Two files, one\nLive Photo")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.title).multilineTextAlignment(.center)
                        Text("Got a Live Photo as a photo and a movie, like IMG_1234.HEIC and IMG_1234.MOV? Pick both and Enliven puts them back together in Photos.")
                            .foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
                    }
                    Button { importing = true } label: {
                        Label("Choose the two files", systemImage: "doc.on.doc").font(.headline).foregroundStyle(Theme.ink).padding(.horizontal, 12).padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent).tint(Theme.accent).controlSize(.large).disabled(working)
                    if working { ProgressView().tint(.white) }
                    if let message {
                        Label(message.text, systemImage: message.ok ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .font(.subheadline).foregroundStyle(message.ok ? Theme.soft : .red.opacity(0.9))
                            .frame(maxWidth: .infinity, alignment: .leading).glassCard(radius: 22)
                    }
                    Spacer()
                    Spacer()
                }
                .padding(28)
            }
            .toolbarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $importing, allowedContentTypes: [.image, .movie], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                Task { await join(urls) }
            }
        }
    }

    private func tile(_ symbol: String, tint: Color) -> some View {
        Image(systemName: symbol).font(.system(size: 34, weight: .medium)).foregroundStyle(tint)
            .frame(width: 88, height: 104)
            .glassEffect(.regular.tint(tint.opacity(0.18)), in: .rect(cornerRadius: 24))
    }

    private func join(_ urls: [URL]) async {
        working = true
        defer { working = false }
        do {
            let kept = try urls.map(Workspace.keep)
            let photos = kept.filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }
            let movies = kept.filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .movie) == true }
            guard photos.count == 1, movies.count == 1 else { throw Failure("Pick exactly one photo and one movie.") }
            let report = await Inspect.report(movie: movies[0], photo: photos[0])
            try await Library.add(photo: photos[0], movie: movies[0],
                                  denied: "Enliven may not add to Photos. Allow it in Settings → Apps → Enliven → Photos.")
            message = (true, report.ok ? "Added to Photos as a Live Photo, ready for the Lock Screen."
                                       : "Added to Photos as a Live Photo. It may not move on the Lock Screen: \(report.lines.first { $0.kind == .fail }?.text ?? "")")
        } catch {
            message = (false, "Photos didn't take them as a Live Photo. \(error.localizedDescription) Check they're the same Live Photo's photo and movie.")
        }
    }
}
