// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "ProcessKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ProcessKit", targets: ["ProcessKit"]),
        // The status line recorder's code (ADR 2026-12-07 claude-status-line-recorder): Foundation only, so the helper
        // in the app bundle (project.yml, KiteStatusLine) stays small and starts fast.
        .library(name: "ClaudeStatusLine", targets: ["ClaudeStatusLine"]),
    ],
    dependencies: [
        .package(path: "../CoreKit"),
    ],
    targets: [
        .target(name: "ClaudeStatusLine", swiftSettings: strictSettings),
        // The same main file the app's helper target compiles; here for the tests, which run it.
        .executableTarget(name: "KiteStatusLine", dependencies: ["ClaudeStatusLine"], swiftSettings: strictSettings),
        .target(name: "ProcessKit", dependencies: ["CoreKit", "ClaudeStatusLine"], swiftSettings: strictSettings),
        .testTarget(
            name: "ProcessKitTests",
            dependencies: ["ProcessKit", "CoreKit", "ClaudeStatusLine", "KiteStatusLine"],
            resources: [.copy("Fixtures")],
            swiftSettings: strictSettings
        ),
    ],
    swiftLanguageModes: [.v6]
)
