// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "FileSystemKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "FileSystemKit", targets: ["FileSystemKit"]),
    ],
    dependencies: [
        .package(path: "../CoreKit"),
    ],
    targets: [
        .target(name: "FileSystemKit", dependencies: ["CoreKit"], swiftSettings: strictSettings),
        .testTarget(
            name: "FileSystemKitTests",
            dependencies: ["FileSystemKit", "CoreKit"],
            swiftSettings: strictSettings
        ),
    ],
    swiftLanguageModes: [.v6]
)
