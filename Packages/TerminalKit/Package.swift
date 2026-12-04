// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "TerminalKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TerminalKit", targets: ["TerminalKit"]),
        // The embeddable terminal's SwiftUI layer (TEMB, docs/DECISIONS.md 2026-11-24).
        .library(name: "TerminalUI", targets: ["TerminalUI"]),
    ],
    dependencies: [
        .package(path: "../CoreKit"),
    ],
    targets: [
        .target(
            name: "TerminalKit",
            dependencies: [
                "CoreKit",
                "TerminalCore",
                "PTYSpawnSupport",
            ],
            resources: [.process("Resources")],
            swiftSettings: strictSettings
        ),
        .target(name: "PTYSpawnSupport"),
        .target(
            name: "TerminalUI",
            dependencies: ["TerminalKit", "CoreKit"],
            resources: [.process("Resources")],
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalUITests",
            dependencies: ["TerminalUI", "TerminalKit", "CoreKit"],
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalKitTests",
            dependencies: ["TerminalKit", "CoreKit", "TerminalCore", "TerminalInputFixtures"],
            exclude: ["Fixtures"],
            swiftSettings: strictSettings
        ),
        .target(name: "TerminalCore", swiftSettings: strictSettings),
        .target(name: "TerminalInputFixtures", path: "Tests/TerminalInputFixtures", swiftSettings: strictSettings),
        .testTarget(
            name: "TerminalCoreTests",
            dependencies: ["TerminalCore", "TerminalInputFixtures"],
            exclude: ["Fixtures"],
            swiftSettings: strictSettings
        ),
    ],
    swiftLanguageModes: [.v6]
)
