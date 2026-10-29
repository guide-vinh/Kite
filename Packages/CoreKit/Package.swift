// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "CoreKit",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CoreKit", targets: ["CoreKit"]),
    ],
    targets: [
        .target(
            name: "CoreKit",
            resources: [.process("Resources")],
            swiftSettings: strictSettings
        ),
        .testTarget(name: "CoreKitTests", dependencies: ["CoreKit"], swiftSettings: strictSettings),
    ],
    swiftLanguageModes: [.v6]
)
