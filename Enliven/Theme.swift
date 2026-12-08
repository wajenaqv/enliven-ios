// Enliven's look: always dark and quiet. A near-black backdrop with a faint blue light, soft white
// text, one soft light-blue accent, and Liquid Glass on top. The icon is the only warm colour.
import SwiftUI

enum Theme {
    /// The one accent: a soft light blue
    static let accent = Color(red: 0.64, green: 0.81, blue: 0.98)
    /// Text and marks that should read as light rather than colour
    static let soft = Color(white: 0.94)
    static let ink = Color(red: 0.035, green: 0.035, blue: 0.06)

    /// Headlines: white fading slightly into the accent
    static let title = LinearGradient(colors: [.white, Color(red: 0.80, green: 0.89, blue: 0.99)], startPoint: .top, endPoint: .bottom)
    /// A thin edge around the video
    static let edge = LinearGradient(colors: [.white.opacity(0.55), accent.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// The full-screen backdrop behind every screen.
struct Backdrop: View {
    var body: some View {
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.5], [0.5, 0.42], [1, 0.5],
            [0, 1], [0.5, 1], [1, 1],
        ], colors: [
            Color(red: 0.06, green: 0.08, blue: 0.12), Color(red: 0.08, green: 0.11, blue: 0.17), Color(red: 0.05, green: 0.07, blue: 0.10),
            Color(red: 0.04, green: 0.06, blue: 0.09), Color(red: 0.09, green: 0.14, blue: 0.21), Color(red: 0.05, green: 0.07, blue: 0.11),
            Theme.ink, Color(red: 0.05, green: 0.07, blue: 0.10), Theme.ink,
        ])
        .ignoresSafeArea()
    }
}

extension View {
    /// A Liquid Glass card.
    func glassCard(radius: CGFloat = 28) -> some View {
        padding(18).glassEffect(.regular, in: .rect(cornerRadius: radius))
    }
}
