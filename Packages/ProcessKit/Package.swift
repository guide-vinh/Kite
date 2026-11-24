// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "ProcessKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ProcessKit", targets: ["ProcessKit"]),
    ],
    dependencies: [
        .package(path: "../CoreKit"),
    ],
    targets: [
        .target(name: "ProcessKit", dependencies: ["CoreKit"], swiftSettings: strictSettings),
        .testTarget(
            name: "ProcessKitTests",
            dependencies: ["ProcessKit", "CoreKit"],
            resources: [.copy("Fixtures")],
            swiftSettings: strictSettings
        ),
    ],
    swiftLanguageModes: [.v6]
)
