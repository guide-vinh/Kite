// swift-tools-version: 6.0
import PackageDescription

/// Developer tool (brief RV1-P2): compares two snapshot render folders and groups the changed images.
/// Not part of the app; no dependencies.
let strictSettings: [SwiftSetting] = [.unsafeFlags(["-warnings-as-errors"])]

let package = Package(
    name: "RenderDiff",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "RenderDiffCore", targets: ["RenderDiffCore"]),
        .executable(name: "render-diff", targets: ["render-diff"]),
    ],
    targets: [
        .target(name: "RenderDiffCore", swiftSettings: strictSettings),
        .executableTarget(name: "render-diff", dependencies: ["RenderDiffCore"], swiftSettings: strictSettings),
        .testTarget(name: "RenderDiffCoreTests", dependencies: ["RenderDiffCore"], swiftSettings: strictSettings),
    ],
    swiftLanguageModes: [.v6]
)
