// swift-tools-version: 6.0
// Live-check harness for Kite (brief LC1): makes a renamed copy of a given Kite.app and its fixtures, guards every
// input event, runs the live checks against the copy by PID and cleans up. No third-party dependencies.
import PackageDescription

let package = Package(
    name: "LiveCheck",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "kite-live-check", targets: ["KiteLiveCheck"]),
        .executable(name: "kite-touch-watch", targets: ["KiteTouchWatch"]),
        .executable(name: "kite-drag-source", targets: ["KiteDragSource"]),
        .library(name: "LiveCheckCore", targets: ["LiveCheckCore"]),
    ],
    targets: [
        // Pure logic, Foundation only, fully tested.
        .target(name: "LiveCheckCore"),
        // AppKit, ApplicationServices, CoreGraphics, ImageIO only.
        .executableTarget(name: "KiteLiveCheck", dependencies: ["LiveCheckCore"]),
        // IDLEWIN: reads the HID state and the cursor only (sends nothing); exits when the person touches the Mac.
        .executableTarget(name: "KiteTouchWatch", dependencies: ["LiveCheckCore"]),
        // TREEFILES: a panel to drag files from, in Finder's place (hosted runs only).
        .executableTarget(name: "KiteDragSource"),
        .testTarget(name: "LiveCheckCoreTests", dependencies: ["LiveCheckCore"]),
    ],
    swiftLanguageModes: [.v6]
)
