// Make: pick a video, choose the stretch and the key photo, add it to Photos as a Live Photo.
import AVKit
import PhotosUI
import SwiftUI

struct MakeView: View {
    @StateObject private var maker = Maker()
    @State private var item: PhotosPickerItem?
    @State private var importing = false
    @State private var choosingPhoto = false

    var body: some View {
        NavigationStack {
            ZStack {
                Backdrop()
                if maker.video == nil { empty } else { editor }
            }
            .toolbar {
                if maker.video != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        pickMenu { Label("New video", systemImage: "plus") }
                    }
                }
            }
            .toolbarTitleDisplayMode(.inline)
            .photosPicker(isPresented: $choosingPhoto, selection: $item, matching: .videos, preferredItemEncoding: .current)
            .onChange(of: item) { _, new in
                guard let new else { return }
                Task { await maker.pick(new); item = nil }   // nil again, so picking the same video again works
            }
            #if DEBUG
            // For testing without taps: launch with  -EnlivenTest <video path>  to open it and add it,
            // or  -EnlivenOpen <video path>  to only open it.
            .task {
                let args = ProcessInfo.processInfo.arguments
                if let i = args.firstIndex(of: "-EnlivenTest"), i + 1 < args.count {
                    await maker.open(URL(fileURLWithPath: args[i + 1]))
                    await maker.make()
                    print("EnlivenTest:", maker.state)
                } else if let i = args.firstIndex(of: "-EnlivenOpen"), i + 1 < args.count {
                    await maker.open(URL(fileURLWithPath: args[i + 1]))
                }
            }
            #endif
            .fileImporter(isPresented: $importing, allowedContentTypes: [.movie]) { result in
                if case .success(let url) = result, let kept = try? Workspace.keep(url) { Task { await maker.open(kept) } }
            }
        }
    }

    // MARK: Before a video is picked

    private var empty: some View {
        VStack(spacing: 22) {
            Spacer()
            Image("Mark").resizable().frame(width: 132, height: 132)
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .shadow(color: .black.opacity(0.5), radius: 30, y: 12)
            VStack(spacing: 10) {
                Text("Bring your Lock Screen\nto life")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.title)
                    .multilineTextAlignment(.center)
                Text("Pick a short video. Enliven turns it into a Live Photo wallpaper that moves.")
                    .font(.body).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
            }
            pickMenu {
                Label("Choose a video", systemImage: "sparkles").font(.headline).foregroundStyle(Theme.ink).padding(.horizontal, 12).padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent).tint(Theme.accent).controlSize(.large)
            if case .loading = maker.state { ProgressView().tint(.white) }
            if case .failed(let text) = maker.state {
                Text(text).font(.footnote).foregroundStyle(.red.opacity(0.9)).multilineTextAlignment(.center).glassCard(radius: 18)
            }
            Spacer()
            Spacer()
        }
        .padding(28)
    }

    private func pickMenu<L: View>(@ViewBuilder label: () -> L) -> some View {
        Menu {
            // A PhotosPicker placed inside a Menu never opens (the menu closes first), so the menu
            // item only asks for the picker, which .photosPicker below presents.
            Button { choosingPhoto = true } label: { Label("From Photos", systemImage: "photo.on.rectangle") }
            Button { importing = true } label: { Label("From Files", systemImage: "folder") }
        } label: { label() }
    }

    // MARK: Editing a video

    private var editor: some View {
        ScrollView {
            VStack(spacing: 18) {
                ZStack(alignment: .bottom) {
                    VideoPlayer(player: maker.player)
                        .aspectRatio(maker.aspect, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Theme.edge, lineWidth: 1.5).opacity(0.7))
                        .shadow(color: .black.opacity(0.45), radius: 24, y: 10)
                    Button { maker.playClip() } label: { Label("Play the clip", systemImage: "play.fill").font(.subheadline.weight(.semibold)) }
                        .buttonStyle(.glass).padding(.bottom, 16)
                }
                .frame(maxHeight: 440)

                VStack(spacing: 18) {
                    if maker.canMove {
                        slider("Clip starts at", value: $maker.start, in: 0...maker.maxStart,
                               note: "The Lock Screen plays at most 5 s, so the clip is the \(fmt(maker.length)) s from here.")
                        Divider().overlay(.white.opacity(0.1))
                    }
                    slider("Key photo", value: Binding(get: { maker.keySeconds }, set: { maker.keySeconds = $0 }),
                           in: maker.minKey...max(maker.minKey, maker.lastFrameSeconds),
                           note: maker.key == nil ? "The last frame. It's what your Lock Screen shows until it moves."
                                                  : "What your Lock Screen shows until it moves. Never in the first 0.5 s.")
                }
                .glassCard()

                Button { Task { await maker.make() } } label: {
                    HStack(spacing: 10) {
                        if maker.isWorking { ProgressView().tint(Theme.ink) } else { Image(systemName: "livephoto") }
                        Text(maker.isWorking ? "Working…" : "Add to Photos")
                    }
                    .font(.headline).foregroundStyle(Theme.ink).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent).tint(Theme.accent).controlSize(.large).disabled(maker.isWorking)

                status
            }
            .padding(.horizontal, 20).padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
    }

    private func slider(_ title: String, value: Binding<Double>, in range: ClosedRange<Double>, note: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.headline).foregroundStyle(.white)
                Spacer()
                Text("\(fmt(value.wrappedValue)) s").font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(Theme.soft)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .glassEffect(.regular.tint(Theme.accent.opacity(0.25)), in: .capsule)
            }
            Slider(value: value, in: range, step: 1 / 30).tint(Theme.accent)
            Text(note).font(.footnote).foregroundStyle(.white.opacity(0.6))
        }
    }

    @ViewBuilder private var status: some View {
        switch maker.state {
        case .working(let text):
            Text(text).font(.subheadline).foregroundStyle(.white.opacity(0.7))
        case .done(let ok, let summary, let lines):
            VStack(alignment: .leading, spacing: 10) {
                Label(summary, systemImage: ok ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.headline).foregroundStyle(ok ? Theme.soft : .orange)
                ForEach(lines, id: \.self) { Text($0).font(.footnote).foregroundStyle(.white.opacity(0.8)) }
                if ok {
                    Text("Open it in Photos → Share → Use as Wallpaper, keep Live on, then lock your phone.")
                        .font(.footnote).foregroundStyle(.white.opacity(0.65))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 22)
        case .failed(let text):
            Text(text).font(.footnote).foregroundStyle(.red.opacity(0.9)).frame(maxWidth: .infinity, alignment: .leading).glassCard(radius: 22)
        default:
            EmptyView()
        }
    }
}

func fmt(_ seconds: Double) -> String { String(format: "%.1f", seconds) }
