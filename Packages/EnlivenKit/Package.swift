// swift-tools-version:5.9
// EnlivenKit: turns a short video into a Live Photo the iPhone Lock Screen plays as a moving
// wallpaper. A copy of the library in github.com/wajenaqv/enliven (the Mac app and CLI); fixes to the
// conversion belong in both.
import PackageDescription

let package = Package(
    name: "EnlivenKit",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "EnlivenKit", targets: ["EnlivenKit"])],
    targets: [.target(name: "EnlivenKit", path: "Sources/EnlivenKit")]
)
