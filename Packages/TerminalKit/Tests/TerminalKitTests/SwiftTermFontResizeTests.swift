import AppKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// A font change on a running session (View > Bigger / Smaller) reflows the grid and updates the pty's window size:
/// SwiftTerm's font setter re-measures the cells and resizes the terminal (`resetFont` → `resize(cols:rows:)` →
/// `sizeChanged`), and `LocalProcessTerminalView.sizeChanged` writes the new size with `TIOCSWINSZ`, which sends the
/// shell SIGWINCH. Read back with `TIOCGWINSZ` on the pty master.
@MainActor
struct SwiftTermFontResizeTests {
    private static let frame = NSRect(x: 0, y: 0, width: 640, height: 320)
    private static let biggerSize = TerminalTestSupport.fontSize * 2
    private static let smallerSize = TerminalTestSupport.fontSize / 2

    private struct GridSize: Equatable {
        let cols: Int
        let rows: Int
    }

    private func startedSession(in directory: URL) throws -> (SwiftTermSession, NSWindow) {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory,
            shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration)
        _ = NSApplication.shared
        let window = NSWindow(contentRect: Self.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = session.terminalView
        try session.start()
        return (session, window)
    }

    /// The pty's window size as the kernel holds it (what the shell reads after SIGWINCH).
    private func ptySize(of session: SwiftTermSession) throws -> GridSize {
        let master = try #require(session.terminalView.process?.childfd)
        var size = winsize()
        try #require(ioctl(master, TIOCGWINSZ, &size) == 0)
        return GridSize(cols: Int(size.ws_col), rows: Int(size.ws_row))
    }

    private func terminalSize(of session: SwiftTermSession) -> GridSize {
        let terminal = session.terminalView.getTerminal()
        return GridSize(cols: terminal.cols, rows: terminal.rows)
    }

    @Test func biggerFontShrinksTheGridAndThePtySize() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, window) = try startedSession(in: directory)
        defer {
            session.terminate()
            window.close()
        }
        let before = try ptySize(of: session)
        #expect(before == terminalSize(of: session))

        session.apply(fontName: TerminalTestSupport.missingFontName, size: Self.biggerSize)

        let after = try ptySize(of: session)
        #expect(after.cols < before.cols)
        #expect(after.rows < before.rows)
        #expect(after == terminalSize(of: session))
    }

    @Test func smallerFontGrowsTheGridAndThePtySize() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, window) = try startedSession(in: directory)
        defer {
            session.terminate()
            window.close()
        }
        let before = try ptySize(of: session)

        session.apply(fontName: TerminalTestSupport.missingFontName, size: Self.smallerSize)

        let after = try ptySize(of: session)
        #expect(after.cols > before.cols)
        #expect(after.rows > before.rows)
        #expect(after == terminalSize(of: session))
    }
}
