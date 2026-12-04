import AppKit
import CoreKit
@testable import Kite
@testable import TerminalKit
import Testing

/// The scrollback keys (KX-03) on a real session, made by the app's own provider and hosted as
/// the window's first responder (never started: no shell runs, nothing reaches any app). Each move goes through the
/// session as the menu's action calls it (`TerminalTabsViewModel.moveFocusedViewport`), moves the view and leaves the
/// keyboard focus in the terminal; on the alternate screen nothing moves and `canMoveViewport` is `false`.
@MainActor
struct TerminalScrollbackHostedTests {
    private static let frame = NSRect(x: 0, y: 0, width: 480, height: 240)

    /// A session with 200 numbered lines, its view first responder of a window that is never shown.
    private static func hosted() throws -> (any TerminalSession, NSView, NSWindow) {
        let session = makeSession()
        let view = try #require(session.view as? NSView)
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        view.frame = frame
        window.contentView = view
        #expect(window.makeFirstResponder(view))
        feed((0 ..< 200).map { "line \($0)" }.joined(separator: "\r\n"), to: session)
        return (session, view, window)
    }

    private static func makeSession() -> any TerminalSession {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        return environment.terminalSessionProvider.makeSession(configuration: TerminalConfiguration(
            workingDirectory: FileManager.default.temporaryDirectory,
            shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
            fontName: "Menlo",
            fontSize: 13
        ))
    }

    /// Program output, as the engine takes it from its PTY.
    private static func feed(_ text: String, to session: any TerminalSession) {
        guard let kite = session as? KiteTerminalSession else {
            return
        }
        kite.engine.feed(Array(text.utf8))
        kite.applyHostChanges()
        kite.gridView.renderNextFrame()
    }

    /// The absolute row of the view's top line, from the engine's own state.
    private static func topRow(_ session: any TerminalSession) -> Int? {
        (session as? KiteTerminalSession)?.gridView.viewport.topLine
    }

    @Test
    func eachMoveScrollsTheViewAndKeepsTheFocus() throws {
        let (session, view, window) = try Self.hosted()
        defer { window.close() }
        #expect(session.canMoveViewport)
        let live = try #require(Self.topRow(session))
        #expect(!session.moveViewport(.bottom), "already live")
        #expect(session.moveViewport(.pageUp))
        let paged = try #require(Self.topRow(session))
        #expect(paged < live)
        #expect(session.moveViewport(.top))
        let top = try #require(Self.topRow(session))
        #expect(top < paged)
        #expect(session.moveViewport(.pageDown))
        #expect(try #require(Self.topRow(session)) > top)
        #expect(session.moveViewport(.bottom))
        #expect(Self.topRow(session) == live)
        #expect(window.firstResponder === view, "the terminal keeps the keyboard focus")
    }

    @Test
    func theAlternateScreenCannotMove() throws {
        let (session, view, window) = try Self.hosted()
        defer { window.close() }
        Self.feed("\u{1B}[?1049h", to: session)
        #expect(!session.canMoveViewport)
        for move in TerminalScrollbackMove.allCases {
            #expect(!session.moveViewport(move), "\(move)")
        }
        Self.feed("\u{1B}[?1049l", to: session)
        #expect(session.canMoveViewport)
        #expect(window.firstResponder === view)
    }
}
