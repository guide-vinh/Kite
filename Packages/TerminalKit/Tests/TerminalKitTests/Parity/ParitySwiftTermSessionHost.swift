import AppKit
import Foundation
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// SwiftTerm's counterpart of `TermPerfSessionHost` (brief KE-B item 5): a real `SwiftTermSession` (real PTY, the
/// system `sh` without rc files, a fresh temp HOME, Menlo 13) whose `KiteTerminalView` is the content view and first
/// responder of an `NSWindow` that is never ordered on screen. Output reaches the view on the main queue
/// (`LocalProcess`), and SwiftTerm marks dirty rows itself (`updateDisplay`, 1/60 s after output, or at once within
/// 150 ms of typed input). AppKit does not display a window that is not on screen: `presentFrame()` stands in for its
/// display pass (`displayIfNeeded()` when the view is marked dirty).
@MainActor
final class ParitySwiftTermSessionHost {
    let directory: URL
    let session: SwiftTermSession
    let window: NSWindow

    var view: KiteTerminalView {
        session.terminalView
    }

    var terminal: SwiftTerm.Terminal {
        view.getTerminal()
    }

    init(columns: Int, rows: Int) throws {
        _ = NSApplication.shared
        directory = try TerminalTestSupport.makeTemporaryDirectory()
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell(), fontName: AgentEngines.menloFontName
        )
        session = TerminalTestSupport.makeSession(configuration)
        // As the app (`SwiftTermSessionProvider` with the Settings length) and as the Kite host (its default).
        session.followScrollback(TerminalScrollbackLength(lines: TerminalDefaults.scrollbackLines))
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: KiteSessionTestSupport.viewSize),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = session.terminalView
        view.resize(cols: columns, rows: rows)
        window.setContentSize(view.getOptimalFrameSize().size)
        window.makeFirstResponder(view)
        try #require(terminal.cols == columns && terminal.rows == rows, "\(terminal.cols) x \(terminal.rows)")
    }

    /// Spawns the shell (SwiftTerm spawns on the calling thread) and requires it running.
    func start() throws {
        try session.start()
        guard case .running = session.state else {
            Issue.record("state: \(session.state)")
            throw CancellationError()
        }
    }

    func close() {
        session.terminate()
        window.orderOut(nil)
        window.contentView = nil
        try? FileManager.default.removeItem(at: directory) // test cleanup; a leftover temp dir is harmless
    }

    /// One display pass: draws what SwiftTerm marked dirty. Returns whether anything was drawn.
    @discardableResult
    func presentFrame() -> Bool {
        guard view.needsDisplay else {
            return false
        }
        view.displayIfNeeded()
        return true
    }

    /// Types `line` + Return through the view's input exit (`send`, which also opens SwiftTerm's immediate display).
    func type(_ line: String) {
        view.send(txt: line + "\r")
    }

    /// Whether a visible row contains `marker`.
    func rowsContain(_ marker: String) -> Bool {
        (0 ..< terminal.rows).contains { row in
            terminal.getLine(row: row)?.translateToString(trimRight: true).contains(marker) ?? false
        }
    }

    /// The character of the visible cell at `column`, `row` (empty outside the screen).
    func text(row: Int, column: Int) -> String {
        guard let line = terminal.getLine(row: row), column < line.count else {
            return ""
        }
        return String(terminal.getCharacter(for: line[column]))
    }

    /// Whether SwiftTerm has output it has not yet marked for display.
    var hasPendingUpdate: Bool {
        terminal.getUpdateRange() != nil
    }
}
