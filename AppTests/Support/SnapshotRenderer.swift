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

    /// Time for SwiftUI to apply an appearance change (`remeasure`).
    static let appearanceUpdateTime: Duration = .milliseconds(50)

    /// Makes SwiftUI update every view of `window` and measure its AppKit-backed controls again, by switching the
    /// window to the other appearance and back. A plain `TextField` keeps the size SwiftUI measured for it until one
    /// of its inputs changes; `layoutIfNeeded` does not measure it again. In full render runs the Settings › General
    /// AI Session field was once kept at the 16 pt height of a 13 pt font while it drew its 17 pt Extra Large text,
    /// so the text sat 2 pt low (brief N1c). An appearance change is an input change: the field gets its font again
    /// and is measured with it (`NSTextFieldCell` sizes logged in `docs/slp/reports/N1c-restore-render-flake.md`).
    static func remeasure(_ window: NSWindow) async throws {
        let original = window.appearance
        let isDark = window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        window.appearance = NSAppearance(named: isDark ? .aqua : .darkAqua)
        window.layoutIfNeeded()
        try await Task.sleep(for: appearanceUpdateTime)
        window.appearance = original
        window.layoutIfNeeded()
        try await Task.sleep(for: appearanceUpdateTime)
    }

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
            #expect(await Poll.until { PopupSettledProbe.isSettled(under: frameView) })
        }
        window.layoutIfNeeded()
        window.displayIfNeeded()
        guard let frameView, let bitmap = frameView.bitmapImageRepForCachingDisplay(in: frameView.bounds) else {
            Issue.record("No view to render")
            return nil
        }
        frameView.cacheDisplay(in: frameView.bounds, to: bitmap)
        let flattened = backdrop.flatMap { flatten(bitmap, onto: $0) } ?? bitmap
        return terminalViews.isEmpty
            ? flattened
            : TerminalViewCapture.overlay(terminalViews, on: flattened, frameView: frameView)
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
