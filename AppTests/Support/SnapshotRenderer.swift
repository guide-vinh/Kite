import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in snapshot output: the directory named by `KITE_SNAPSHOT_DIR` (pass `TEST_RUNNER_KITE_SNAPSHOT_DIR=...` to
/// xcodebuild). Without it every snapshot test returns at once, so `make test` never depends on machine state.
@MainActor
enum SnapshotRenderer {
    static let appearances: [(name: String, appearance: NSAppearance.Name)] = [
        ("light", .aqua), ("dark", .darkAqua),
    ]
    static let windowSize = NSSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)
    /// Time for SwiftUI to apply state changes and finish implicit animations before a render.
    static let settleTime: Duration = .milliseconds(400)
    /// Time between two draws of a window with a popup card that must agree before it is captured (`stableFrame`).
    static let stableFrameInterval: Duration = .milliseconds(50)

    /// The environment variable naming the output directory.
    nonisolated static let outputDirectoryVariable = "KITE_SNAPSHOT_DIR"

    /// Snapshots are requested. Opt-in tests that only write evidence use it as `.enabled(if:)`, so without it they
    /// report as skipped, not passed.
    nonisolated static var isEnabled: Bool {
        ProcessInfo.processInfo.environment[outputDirectoryVariable] != nil
    }

    /// The output directory (created), or `nil` when snapshots are not requested.
    static func outputDirectory() throws -> URL? {
        guard let path = ProcessInfo.processInfo.environment[outputDirectoryVariable] else {
            return nil
        }
        let url = URL(filePath: path, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// A key-looking window (active colors) hosting `content` in `appearance`.
    static func window(with content: some View, appearance: NSAppearance.Name, size: NSSize = windowSize) -> NSWindow {
        HostingWindowFactory.makeWindow(with: content, size: size, appearance: appearance, appearsKey: true)
    }

    /// Lets the window settle, then writes its whole frame (title bar included) as `<name>-<appearance>.png`.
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
        guard let output = try await capture(window, backdrop: backdrop, terminalViews: terminalViews) else {
            return
        }
        try write(output, to: directory.appending(path: "\(name)-\(appearance).png"))
    }

    /// Lets the window settle, then returns its whole frame (title bar included), flattened onto `backdrop` if given
    /// (see `render`), with each visible view of `terminalViews` drawn over its place from a capture of its own
    /// (`TerminalViewCapture`). Records an issue and returns `nil` when there is nothing to capture.
    static func capture(
        _ window: NSWindow,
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

    /// Writes `image` as a PNG file at `url`.
    static func write(_ image: NSBitmapImageRep, to url: URL) throws {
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
