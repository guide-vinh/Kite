// swift-tools-version: 6.0
// UX1 live-check tool (brief docs/slp/briefs/UX1-fixes.md, "P7 live-check tool"). Not part of the app: no
// dependency, built by scripts/live-check/ux1/run.sh under the heavy lock.
import PackageDescription

let package = Package(
    name: "KiteUX1LiveCheck",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "kite-ux1-check", targets: ["kite-ux1-check"])],
    targets: [
        // Pure parts (no AppKit, no process, no input): gates, guards, rename plan, pass rules, finders, catalog.
        .target(name: "UX1CheckCore"),
        // The driver: copy, fixtures, launch, AX reads, guarded input, screenshots, cleanup, --self-test.
        .executableTarget(name: "kite-ux1-check", dependencies: ["UX1CheckCore"]),
    ]
)
