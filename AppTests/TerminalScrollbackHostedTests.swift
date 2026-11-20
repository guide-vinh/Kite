import AppKit
import CoreKit
@testable import Kite
@testable import TerminalKit
import Testing

/// The scrollback keys (KX-03) on a real session of each engine, made by the app's own engine switch and hosted as
/// the window's first responder (never started: no shell runs, nothing reaches any app). Each move goes through the
/// session as the menu's action calls it (`TerminalTabsViewModel.moveFocusedViewport`), moves the view and leaves the
/// keyboard focus in the terminal; on the alternate screen nothing moves and `canMoveViewport` is `false`.
@MainActor
struct TerminalScrollbackHostedTests {
    private static let frame = NSRect(x: 0, y: 0, width: 480, height: 240)

    /// A session of `engine` with 200 numbered lines, its view first responder of a window that is never shown.
    private static func hosted(_ engine: TerminalEngineChoice) throws -> (any TerminalSession, NSView, NSWindow) {
        let session = makeSession(engine)
        let view = try #require(session.view as? NSView)
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        view.frame = frame
        window.contentView = view
        #expect(window.makeFirstResponder(view))
        feed((0 ..< 200).map { "line \($0)" }.joined(separator: "\r\n"), to: session)
        return (session, view, window)
    }

    private static func makeSession(_ engine: TerminalEngineChoice) -> any TerminalSession {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        let store = environment.settingsStore
        let saved = store.value(for: AppSettings.terminalEngine)
        store.set(engine, for: AppSettings.terminalEngine)
        defer { store.set(saved, for: AppSettings.terminalEngine) }
        return environment.terminalSessionProvider.makeSession(configuration: TerminalConfiguration(
            workingDirectory: FileManager.default.temporaryDirectory,
            shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
            fontName: "Menlo",
            fontSize: 13
        ))
    }

    /// Program output, as each engine takes it from its PTY.
    private static func feed(_ text: String, to session: any TerminalSession) {
        if let kite = session as? KiteTerminalSession {
            kite.engine.feed(Array(text.utf8))
            kite.applyHostChanges()
            kite.gridView.renderNextFrame()
        } else if let swiftTerm = session as? SwiftTermSession {
            swiftTerm.terminalView.feed(text: text)
        }
    }

    /// The absolute row of the view's top line, from each engine's own state.
    private static func topRow(_ session: any TerminalSession) -> Int? {
        if let kite = session as? KiteTerminalSession {
            return kite.gridView.viewport.topLine
        }
        if let swiftTerm = session as? SwiftTermSession {
            return swiftTerm.terminalView.getTerminal().getTopVisibleRow()
        }
        return nil
    }

    @Test(arguments: TerminalEngineChoice.allCases)
    func eachMoveScrollsTheViewAndKeepsTheFocus(engine: TerminalEngineChoice) throws {
        let (session, view, window) = try Self.hosted(engine)
        defer { window.close() }
        #expect(session.canMoveViewport, "\(engine)")
        let live = try #require(Self.topRow(session))
        #expect(!session.moveViewport(.bottom), "\(engine): already live")
        #expect(session.moveViewport(.pageUp))
        let paged = try #require(Self.topRow(session))
        #expect(paged < live, "\(engine)")
        #expect(session.moveViewport(.top))
        let top = try #require(Self.topRow(session))
        #expect(top < paged, "\(engine)")
        #expect(session.moveViewport(.pageDown))
        #expect(try #require(Self.topRow(session)) > top, "\(engine)")
        #expect(session.moveViewport(.bottom))
        #expect(Self.topRow(session) == live, "\(engine)")
        #expect(window.firstResponder === view, "\(engine): the terminal keeps the keyboard focus")
    }

    @Test(arguments: TerminalEngineChoice.allCases)
    func theAlternateScreenCannotMove(engine: TerminalEngineChoice) throws {
        let (session, view, window) = try Self.hosted(engine)
        defer { window.close() }
        Self.feed("\u{1B}[?1049h", to: session)
        #expect(!session.canMoveViewport, "\(engine)")
        for move in TerminalScrollbackMove.allCases {
            #expect(!session.moveViewport(move), "\(engine) \(move)")
        }
        Self.feed("\u{1B}[?1049l", to: session)
        #expect(session.canMoveViewport, "\(engine)")
        #expect(window.firstResponder === view)
    }
}
