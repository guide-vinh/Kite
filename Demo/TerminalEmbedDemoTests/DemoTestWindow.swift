import AppKit
import CoreKit
import Foundation
import SwiftUI
import Testing

/// A window with the demo's window content, and the waits of `DemoTerminalHostedTests`. The window is ordered on screen
/// without taking key: the engine draws the shell's output on its display link, which runs only for a window on
/// screen. Closed by the test.
@MainActor
final class DemoTestWindow {
    static let appearances: [(label: String, name: NSAppearance.Name)] = [("light", .aqua), ("dark", .darkAqua)]
    /// How long a real shell may take to start and answer (a login shell reads the user's profile).
    static let shellTimeout: Duration = .seconds(30)
    static let pollInterval: Duration = .milliseconds(50)
    /// Time for the display link to draw the last output before a PNG is written.
    static let settleTime: Duration = .milliseconds(500)
    /// How long a typed line may take to show before it is typed again.
    static let retypeInterval: Duration = .seconds(5)
    /// The scrollback read on each poll.
    static let readLines = 2000
    static let readBytes = 256 * 1024
    /// The nonce's length after its prefix, and where its typed command splits it in two.
    static let nonceLength = 12
    static let nonceSplit = 6
    /// The font change: this many steps larger.
    static let fontSteps = 3
    /// The variable naming the PNG folder.
    static let snapshotDirectoryVariable = "KITE_DEMO_SNAPSHOT_DIR"

    private let window: NSWindow

    init(terminal: DemoTerminal, appearance: NSAppearance.Name) {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: DemoLayout.windowWidth, height: DemoLayout.windowHeight),
            styleMask: [.titled, .resizable], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: appearance)
        window.contentView = NSHostingView(rootView: DemoWindowContent(terminal: terminal))
        window.orderFrontRegardless()
        layOut()
    }

    func layOut() {
        window.contentView?.layoutSubtreeIfNeeded()
        window.layoutIfNeeded()
        window.displayIfNeeded()
    }

    func close() {
        window.close()
    }

    /// Whether `view` is in this window with a size (SwiftUI placed the session's view), within the timeout.
    func waitUntilShown(_ view: @MainActor () -> NSView?) async -> Bool {
        let deadline = ContinuousClock.now + Self.shellTimeout
        while ContinuousClock.now < deadline {
            layOut()
            if let shown = view(), shown.window === window, shown.bounds.width > 0, shown.bounds.height > 0 {
                return true
            }
            try? await Task.sleep(for: Self.pollInterval) // A cancelled sleep only ends the wait early.
        }
        return false
    }

    /// Writes `<name>-window.png` (the whole window, title bar included) and `<name>-terminal.png` (the terminal view
    /// alone) after `settleTime` for the last frames, both as the screen composites them: a SwiftTerm view captured on
    /// its own and flattened onto its layer's background (its glyphs come out wrong in a shared context, and its
    /// default-background cells are transparent there, `TerminalViewCapture`), the Kite grid drawn by its own
    /// `draw(_:)` (a capture cannot read its layer, `TerminalGridCapture`). Returns the window capture and the view it
    /// is of, for the pixel checks (`DemoCaptureChecks`).
    func writePNGs(named name: String, terminal: NSView) async throws -> DemoCapture {
        try await Task.sleep(for: Self.settleTime)
        layOut()
        guard let frameView = window.contentView?.superview ?? window.contentView,
              let captured = try await SnapshotRenderer.capture(
                  window, terminalViews: TerminalViewCapture.swiftTermViews(under: frameView)
              )
        else {
            throw DemoTestError.nothingToRender
        }
        let image = try TerminalGridCapture.overlay(
            TerminalGridCapture.gridViews(under: frameView), on: captured, frameView: frameView
        )
        let folder = try Self.snapshotDirectory()
        try Self.png(image).write(to: folder.appending(path: "\(name)-window.png"))
        try Self.png(Self.alone(terminal)).write(to: folder.appending(path: "\(name)-terminal.png"))
        return DemoCapture(image: image, frameView: frameView)
    }

    /// The terminal view drawn on its own: the Kite grid inside it, or the SwiftTerm view with its caret.
    private static func alone(_ terminal: NSView) throws -> NSBitmapImageRep {
        if let grid = TerminalGridCapture.gridViews(under: terminal).first {
            return try TerminalGridCapture.drawDirectly(grid)
        }
        guard let bitmap = TerminalViewCapture.captureAlone(terminal) else {
            throw DemoTestError.nothingToRender
        }
        return bitmap
    }

    private static func png(_ bitmap: NSBitmapImageRep) throws -> Data {
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw DemoTestError.nothingToRender
        }
        return data
    }

    static func snapshotDirectory() throws -> URL {
        let folder = ProcessInfo.processInfo.environment[snapshotDirectoryVariable]
            .map { URL(filePath: $0, directoryHint: .isDirectory) }
            ?? FileManager.default.temporaryDirectory.appending(path: "TerminalEmbedDemo", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    static func makeTemporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "terminal-embed-demo-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// The surface's session once it started, or `nil` (with its error recorded) when it did not within the timeout.
    static func session(of terminal: DemoTerminal) async -> (any TerminalSession)? {
        let deadline = ContinuousClock.now + shellTimeout
        while ContinuousClock.now < deadline {
            if let session = terminal.surface.session {
                return session
            }
            if let error = terminal.surface.error {
                Issue.record("The demo terminal failed: \(error)")
                return nil
            }
            try? await Task.sleep(for: pollInterval) // A cancelled sleep only ends the wait early.
        }
        Issue.record("The demo terminal did not start")
        return nil
    }

    /// Types `line` once the shell printed something (its prompt), again every `retypeInterval` while `text` does not
    /// show (a line typed while the shell still starts can be dropped by its line editor); whether `text` showed in
    /// `session`'s text within the timeout. On failure the text read last is recorded with the issue.
    static func type(_ line: String, until text: String, in session: any TerminalSession) async -> Bool {
        _ = await firstMatch(in: session) { $0.contains(where: { !$0.isWhitespace }) ? true : nil }
        let deadline = ContinuousClock.now + shellTimeout
        var lastText = ""
        while ContinuousClock.now < deadline {
            session.typeLine(line)
            let retypeAt = ContinuousClock.now + retypeInterval
            while ContinuousClock.now < min(retypeAt, deadline) {
                lastText = await session.scrollbackText(maxLines: readLines, maxBytes: readBytes)
                if lastText.contains(text) {
                    return true
                }
                try? await Task.sleep(for: pollInterval) // A cancelled sleep only ends the wait early.
            }
        }
        Issue.record("\(text) never showed; the terminal held:\n\(lastText)")
        return false
    }

    /// The pty's columns as `stty size` reports them after typing it, tagged with `marker`.
    static func columns(of session: any TerminalSession, marker: String) async -> Int? {
        let tag = "cols-\(marker):"
        // Typed with a split tag: only the output holds it in one piece.
        session.typeLine("echo \"cols\"\"-\(marker):\" $(stty size)")
        return await firstMatch(in: session) { text in
            guard let line = text.components(separatedBy: .newlines).last(where: { $0.contains(tag) }),
                  let field = line.components(separatedBy: tag).last?.split(separator: " ").last
            else {
                return nil
            }
            return Int(field)
        }
    }

    /// Polls `session`'s scrollback until `match` returns a value, or `nil` after the timeout.
    private static func firstMatch<Value>(
        in session: any TerminalSession, _ match: (String) -> Value?
    ) async -> Value? {
        let deadline = ContinuousClock.now + shellTimeout
        while ContinuousClock.now < deadline {
            if let value = await match(session.scrollbackText(maxLines: readLines, maxBytes: readBytes)) {
                return value
            }
            try? await Task.sleep(for: pollInterval) // A cancelled sleep only ends the wait early.
        }
        return nil
    }
}
