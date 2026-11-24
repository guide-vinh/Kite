import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Snapshot fixtures run in one of two modes (brief RV1-P3 B):
/// - *render*: `KITE_SNAPSHOT_DIR` names the output directory (xcodebuild `TEST_RUNNER_KITE_SNAPSHOT_DIR=...`); every
///   capture is audited (`SnapshotAudit`) and written as a PNG;
/// - *audit* (`make test`): no output directory; the same fixtures, the reduced matrix (`RenderMatrix`), every capture
///   audited, no PNG. On by default; `KITE_LAYOUT_AUDIT=0` turns it off (then the fixtures are skipped, as before).
@MainActor
enum SnapshotRenderer {
    nonisolated static let appearances: [RenderMatrix.Appearance] = [
        ("light", .aqua), ("dark", .darkAqua),
    ]
    static let windowSize = NSSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)
    /// Time for SwiftUI to apply state changes and finish implicit animations before a render.
    static let settleTime: Duration = .milliseconds(400)
    /// Time between two draws of a window with a popup card that must agree before it is captured (`stableFrame`).
    static let stableFrameInterval: Duration = .milliseconds(50)

    /// The environment variable naming the output directory.
    nonisolated static let outputDirectoryVariable = "KITE_SNAPSHOT_DIR"

    /// PNG renders are requested (`KITE_SNAPSHOT_DIR` is set). Tests that only write render evidence (measured
    /// tables) use it as `.enabled(if:)`.
    nonisolated static var isRendering: Bool {
        ProcessInfo.processInfo.environment[outputDirectoryVariable] != nil
    }

    /// The snapshot fixtures run: rendering, or audit mode (on unless `KITE_LAYOUT_AUDIT=0`). Snapshot suites use it
    /// as `.enabled(if:)`, so with neither they report as skipped, not passed.
    nonisolated static var isEnabled: Bool {
        isRendering || SnapshotAudit.isOn
    }

    /// A folder of this test process for evidence files written in audit mode (created by `outputDirectory`).
    private static let auditDirectory = FileManager.default.temporaryDirectory
        .appending(
            path: "kite-snapshot-audit-\(ProcessInfo.processInfo.processIdentifier)",
            directoryHint: .isDirectory
        )

    /// The output directory (created): `KITE_SNAPSHOT_DIR` when rendering, this process's temporary folder in audit
    /// mode, `nil` when the fixtures do not run.
    static func outputDirectory() throws -> URL? {
        let url: URL
        if let path = ProcessInfo.processInfo.environment[outputDirectoryVariable] {
            url = URL(filePath: path, directoryHint: .isDirectory)
        } else if isEnabled {
            url = auditDirectory
        } else {
            return nil
        }
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// A key-looking window (active colors) hosting `content` in `appearance`. Opened by a snapshot fixture, closing it
    /// drops its content controller one main-actor turn later (`dropsContentWhenClosed`).
    static func window(with content: some View, appearance: NSAppearance.Name, size: NSSize = windowSize) -> NSWindow {
        let window = HostingWindowFactory.makeWindow(
            with: content, size: size, appearance: appearance, appearsKey: true
        )
        if isSnapshotFixture {
            dropsContentWhenClosed(window)
        }
        return window
    }

    /// The running test is a snapshot fixture (declared under `AppTests/Snapshots/`). Other tests keep the shipped
    /// teardown, which `ProjectWindowReleaseTests` documents (UX1 review C m8: no teardown change in the harness).
    private static var isSnapshotFixture: Bool {
        Test.current?.sourceLocation.filePath.contains(snapshotsFolder) == true
    }

    private static let snapshotsFolder = "/AppTests/Snapshots/"

    /// AppKit keeps a closed window alive (`ProjectWindowReleaseTests`), and with it its SwiftUI graph. `make test`
    /// hosts every snapshot fixture in one process, and the graphs of hundreds of closed windows ran AttributeGraph out
    /// of data space ("exhausted data space" in `GitCommitSnapshotTests`, RV1-P3). Dropping the controller after the
    /// close frees the graph; deferred one turn so the close itself finishes with its content in place.
    private static func dropsContentWhenClosed(_ window: NSWindow) {
        _ = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: window, queue: .main
        ) { [weak window] _ in
            let closed = window
            Task { @MainActor in
                closed?.contentViewController = nil
            }
        }
    }

    /// Lets the window settle, audits it as `<name>-<appearance>`, then writes its whole frame (title bar included) as
    /// `<name>-<appearance>.png` (when rendering).
    /// - Parameter backdrop: flattens the image onto this color. SwiftTerm clears its backing store to transparent
    ///   and lets its layer's background color show through; `cacheDisplay` has no layer background, so those pixels
    ///   come out transparent. Pass the terminal background so they show what the window server composites.
    /// - Parameter terminalViews: real SwiftTerm views to draw on their own (`TerminalViewCapture`).
    static func render(
        _ window: NSWindow,
        name: String,
        appearance: String,
        in directory: URL,
        backdrop: CGColor? = nil,
        terminalViews: [NSView] = []
    ) async throws {
        let snapshot = "\(name)-\(appearance)"
        guard let output = try await capture(
            window, snapshot: snapshot, backdrop: backdrop, terminalViews: terminalViews
        ) else {
            return
        }
        try write(output, to: directory.appending(path: "\(snapshot).png"))
    }

    /// Lets the window settle, then returns its whole frame (title bar included), flattened onto `backdrop` if given
    /// (see `render`), with each visible view of `terminalViews` drawn over its place from a capture of its own
    /// (`TerminalViewCapture`). Records an issue and returns `nil` when there is nothing to capture.
    /// - Parameter snapshot: the snapshot's name; given, the window is audited (`SnapshotAudit`) on the capture
    ///   flattened onto `backdrop`, before the terminal views are drawn over it (their insides are not audited, and
    ///   drawing them could cover a label over a terminal view). `nil` (tests that only probe pixels): no audit.
    static func capture(
        _ window: NSWindow,
        snapshot: String? = nil,
        backdrop: CGColor? = nil,
        terminalViews: [NSView] = []
    ) async throws -> NSBitmapImageRep? {
        try await Task.sleep(for: settleTime)
        let frameView = window.contentView?.superview ?? window.contentView
        if let frameView {
            #expect(await Poll.until {
                PopupSettledProbe.isSettled(under: frameView) && !PopupSettledProbe.hasProjectedLayer(under: frameView)
            })
        }
        // The terminal views are left out of the window's own pass and drawn from captures of their own below
        // (`TerminalViewCapture.hide`, brief 49 fix round 2, R1).
        let shown = TerminalViewCapture.hide(terminalViews)
        defer { TerminalViewCapture.show(shown) }
        // The SwiftTerm views the window's pass does draw stay inside their bounds (brief 49 fix round 3).
        let drawnByWindow = (frameView.map(TerminalViewCapture.swiftTermViews(under:)) ?? []).filter { view in
            !terminalViews.contains { $0 === view }
        }
        let clipped = TerminalViewCapture.clip(drawnByWindow)
        defer { TerminalViewCapture.unclip(clipped) }
        guard let frameView, var bitmap = draw(frameView) else {
            Issue.record("No view to render")
            return nil
        }
        if PopupSettledProbe.hasCard(under: frameView) {
            bitmap = try await stableFrame(of: frameView, first: bitmap)
        }
        TerminalViewCapture.show(shown)
        let flattened = backdrop.flatMap { flatten(bitmap, onto: $0) } ?? bitmap
        if let snapshot {
            SnapshotAudit.run(window, bitmap: flattened, snapshot: snapshot)
        }
        return terminalViews.isEmpty
            ? flattened
            : TerminalViewCapture.overlay(terminalViews, on: flattened, frameView: frameView)
    }

    /// `view` laid out, displayed and drawn into a new bitmap (`nil` when it has no size).
    private static func draw(_ view: NSView) -> NSBitmapImageRep? {
        view.window?.layoutIfNeeded()
        view.window?.displayIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return nil
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap
    }

    /// A frame of `view` equal to the one drawn `stableFrameInterval` before it, starting from `first`. With a popup
    /// card, a settled card has once been drawn with its plate and shadow at the window's top-left corner while the
    /// card itself was in place (brief V1a, `discard-mixed-paper-extraLarge-dark`, 1 of 5 runs). Two equal frames in
    /// a row are the card at rest. Records an issue if no two frames agree within `Poll`'s deadline.
    private static func stableFrame(of view: NSView, first: NSBitmapImageRep) async throws -> NSBitmapImageRep {
        var previous = first
        let deadline = ContinuousClock.now + Poll.defaultTimeout
        while ContinuousClock.now < deadline {
            try await Task.sleep(for: stableFrameInterval)
            guard let next = draw(view) else {
                break
            }
            if samePixels(previous, next) {
                return next
            }
            print("[SnapshotRenderer] a popup frame changed between two draws; drawing again") // Counted in run logs.
            previous = next
        }
        Issue.record("The popup's frames did not settle")
        return previous
    }

    /// Two bitmaps of the same layout with the same bytes.
    private static func samePixels(_ first: NSBitmapImageRep, _ second: NSBitmapImageRep) -> Bool {
        guard first.pixelsWide == second.pixelsWide, first.pixelsHigh == second.pixelsHigh,
              first.bytesPerRow == second.bytesPerRow, first.bitmapFormat == second.bitmapFormat,
              let lhs = first.bitmapData, let rhs = second.bitmapData
        else {
            return false
        }
        return memcmp(lhs, rhs, first.bytesPerRow * first.pixelsHigh) == 0
    }

    /// Writes `image` as a PNG file at `url` when rendering; in audit mode it writes nothing (no encoding).
    static func write(_ image: NSBitmapImageRep, to url: URL) throws {
        guard isRendering else {
            return
        }
        guard let png = image.representation(using: .png, properties: [:]) else {
            Issue.record("PNG encoding failed")
            return
        }
        try png.write(to: url)
    }

    /// `bitmap` drawn over a fill of `color` (transparent pixels then show `color`).
    static func flatten(_ bitmap: NSBitmapImageRep, onto color: CGColor) -> NSBitmapImageRep? {
        guard let image = bitmap.cgImage,
              let context = CGContext(
                  data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else {
            return nil
        }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.setFillColor(color)
        context.fill(rect)
        context.draw(image, in: rect)
        return context.makeImage().map(NSBitmapImageRep.init(cgImage:))
    }
}
