// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "GitKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GitKit", targets: ["GitKit"]),
    ],
    dependencies: [
        .package(path: "../CoreKit"),
    ],
    targets: [
        .target(name: "GitKit", dependencies: ["CoreKit"], swiftSettings: strictSettings),
        .testTarget(name: "GitKitTests", dependencies: ["GitKit", "CoreKit"], swiftSettings: strictSettings),
    ],
    swiftLanguageModes: [.v6]
)
