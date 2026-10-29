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

    /// The output directory (created), or `nil` when snapshots are not requested.
    static func outputDirectory() throws -> URL? {
        guard let path = ProcessInfo.processInfo.environment["KITE_SNAPSHOT_DIR"] else {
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
    static func render(
        _ window: NSWindow,
        name: String,
        appearance: String,
        in directory: URL,
        backdrop: CGColor? = nil
    ) async throws {
        try await Task.sleep(for: settleTime)
        window.layoutIfNeeded()
        window.displayIfNeeded()
        let frameView = window.contentView?.superview ?? window.contentView
        guard let frameView, let bitmap = frameView.bitmapImageRepForCachingDisplay(in: frameView.bounds) else {
            Issue.record("No view to render")
            return
        }
        frameView.cacheDisplay(in: frameView.bounds, to: bitmap)
        let output = backdrop.flatMap { flatten(bitmap, onto: $0) } ?? bitmap
        guard let png = output.representation(using: .png, properties: [:]) else {
            Issue.record("PNG encoding failed")
            return
        }
        try png.write(to: directory.appending(path: "\(name)-\(appearance).png"))
    }

    private static func flatten(_ bitmap: NSBitmapImageRep, onto color: CGColor) -> NSBitmapImageRep? {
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
