// Enliven for iPhone: make Lock Screen Live Photos on the phone itself.
import SwiftUI

@main
struct EnlivenPhoneApp: App {
    // Debug builds open on Join with  -EnlivenTab join  (for screenshots).
    @State private var tab = ProcessInfo.processInfo.arguments.contains("join") ? 1 : 0

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                Tab("Make", systemImage: "livephoto", value: 0) { MakeView() }
                Tab("Join", systemImage: "rectangle.stack.badge.plus", value: 1) { JoinView() }
            }
            .tint(Theme.accent)
            .preferredColorScheme(.dark)
        }
    }
}
