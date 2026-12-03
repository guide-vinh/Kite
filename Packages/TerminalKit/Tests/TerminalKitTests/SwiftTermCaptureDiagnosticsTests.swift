import AppKit
import CoreKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// Opt-in evidence (step 22 fix round B1), only with `KITE_SNAPSHOT_DIR` set: one unstarted terminal view in a
/// window of this test process, in three states (12 pt with scrollback, 36 pt with scrollback, 36 pt without), each
/// captured with `cacheDisplay` of the view, `cacheDisplay` of the window's frame view and the layer's
/// `render(in:)`; the geometry flags are logged to `b1-capture-log.txt`. Writes files, asserts nothing about pixels.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct SwiftTermCaptureDiagnosticsTests {
    private static let frame = NSRect(x: 0, y: 0, width: 640, height: 320)
    private static let background = TerminalColor(rgb: 0xF7F8FA)
    private static let scrollbackLines = 40
    private static let shortLines = 2

    private nonisolated static var outputDirectory: URL? {
        ProcessInfo.processInfo.environment["KITE_SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    }

    private static func theme() -> TerminalTheme {
        let gray = TerminalColor(rgb: 0x777777)
        let ansi = TerminalANSIPalette(
            black: gray, red: TerminalColor(rgb: 0xC00000), green: TerminalColor(rgb: 0x00A000), yellow: gray,
            blue: TerminalColor(rgb: 0x0000C0), magenta: gray, cyan: gray, white: gray, brightBlack: gray,
            brightRed: gray, brightGreen: gray, brightYellow: gray, brightBlue: gray, brightMagenta: gray,
            brightCyan: gray, brightWhite: gray
        )
        return TerminalTheme(
            foreground: TerminalColor(rgb: 0x111113), background: background,
            cursor: TerminalColor(rgb: 0x1877D2), selection: TerminalColor(rgb: 0x1877D2, alpha: 0.2), ansi: ansi
        )
    }

    private static func sample(lines: Int) -> String {
        (1 ... lines).map { "\u{1B}[31mline \($0)\u{1B}[0m top-to-bottom ABC" }.joined(separator: "\r\n")
    }

    private struct Scenario {
        let name: String
        let fontSize: Double
        let lines: Int
    }

    private static let scenarios = [
        Scenario(name: "12pt-scrolled", fontSize: 12, lines: scrollbackLines),
        Scenario(name: "36pt-scrolled", fontSize: 36, lines: scrollbackLines),
        Scenario(name: "36pt-unscrolled", fontSize: 36, lines: shortLines),
    ]

    @Test(.enabled(if: outputDirectory != nil)) func captureTheSameTerminalThreeWays() async throws {
        let directory = try #require(Self.outputDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var log: [String] = []
        for scenario in Self.scenarios {
            log += try await capture(scenario, into: directory)
        }
        try log.joined(separator: "\n").write(
            to: directory.appending(path: "b1-capture-log.txt"), atomically: true, encoding: .utf8
        )
    }

    /// SwiftTerm draws glyphs with `CTFontDrawGlyphs` (`AppleTerminalView.swift` 2123/2126) and never sets the
    /// context's text matrix; the text matrix is not part of the graphics state, so in a context shared with views
    /// drawn earlier (an ancestor's `cacheDisplay`) it is whatever they left. The same view drawn into a fresh
    /// context with an identity and with a vertically flipped text matrix: glyphs flip and rows swap order, cell
    /// backgrounds (plain fills) stay put — what `fs-code-max` showed.
    @Test(.enabled(if: outputDirectory != nil)) func textMatrixLeftInTheContextFlipsTheGlyphs() async throws {
        let directory = try #require(Self.outputDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let session = try makeSession()
        _ = NSApplication.shared
        let window = NSWindow(contentRect: Self.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = session.terminalView
        defer { window.close() }
        session.terminalView.feed(text: Self.sample(lines: Self.shortLines) + "\r\n\u{1B}[7m inverse \u{1B}[0m")
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        let matrices: [(String, CGAffineTransform)] = [
            ("identity", .identity), ("flipped", CGAffineTransform(scaleX: 1, y: -1)),
            ("flipped-translated", CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: Self.frame.height)),
        ]
        for (name, matrix) in matrices {
            try write(draw(session.terminalView, textMatrix: matrix), directory, "b1-textmatrix-\(name)")
        }
    }

    private func makeSession() throws -> SwiftTermSession {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: nil
        )
        return TerminalTestSupport.makeSession(TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular).fontName, fontSize: 36,
            theme: Self.theme()
        ))
    }

    private func draw(_ view: NSView, textMatrix: CGAffineTransform) -> NSBitmapImageRep? {
        let width = Int(view.bounds.width)
        let height = Int(view.bounds.height)
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.textMatrix = textMatrix
        view.displayIgnoringOpacity(view.bounds, in: NSGraphicsContext(cgContext: context, flipped: false))
        return context.makeImage().map(NSBitmapImageRep.init(cgImage:))
    }

    private func capture(_ scenario: Scenario, into directory: URL) async throws -> [String] {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: nil
        )
        let session = TerminalTestSupport.makeSession(TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular).fontName, fontSize: 12,
            theme: Self.theme()
        ))
        _ = NSApplication.shared
        let window = NSWindow(contentRect: Self.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = session.terminalView
        defer { window.close() }
        let view = session.terminalView
        var log = ["== \(scenario.name)", flags(view, "initial")]
        session.apply(
            fontName: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular).fontName,
            size: scenario.fontSize
        )
        log.append(flags(view, "after font"))
        view.feed(text: Self.sample(lines: scenario.lines))
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        window.displayIfNeeded()
        let terminal = view.getTerminal()
        log
            .append(flags(view, "after feed") +
                " rows=\(terminal.rows) yDisp=\(terminal.buffer.yDisp) scrollPosition=\(view.scrollPosition)")
        log.append("subviews=\(view.subviews.map { "\(type(of: $0)) \($0.frame) hidden=\($0.isHidden)" })")
        try write(cacheDisplay(of: view), directory, "b1-\(scenario.name)-view-cacheDisplay")
        if let frameView = view.superview {
            try write(cacheDisplay(of: frameView), directory, "b1-\(scenario.name)-frameview-cacheDisplay")
        }
        try write(layerRender(of: view), directory, "b1-\(scenario.name)-layer-render")
        return log
    }

    private func flags(_ view: NSView, _ label: String) -> String {
        let layer = view.layer
        return "\(label): isFlipped=\(view.isFlipped) contentsAreFlipped=\(layer?.contentsAreFlipped() ?? false) "
            + "isGeometryFlipped=\(layer?.isGeometryFlipped ?? false) transform=\(layer.map { CATransform3DIsIdentity($0.transform) } ?? true ? "identity" : "non-identity") "
            + "bounds=\(view.bounds)"
    }

    private func cacheDisplay(of view: NSView) -> NSBitmapImageRep? {
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return nil
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap
    }

    private func layerRender(of view: NSView) -> NSBitmapImageRep? {
        guard let layer = view.layer, let scale = view.window?.backingScaleFactor else {
            return nil
        }
        let width = Int(view.bounds.width * scale)
        let height = Int(view.bounds.height * scale)
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.scaleBy(x: scale, y: scale)
        layer.render(in: context)
        return context.makeImage().map(NSBitmapImageRep.init(cgImage:))
    }

    private func write(_ image: NSBitmapImageRep?, _ directory: URL, _ name: String) throws {
        let png = try #require(image?.representation(using: .png, properties: [:]))
        try png.write(to: directory.appending(path: "\(name).png"))
    }
}
