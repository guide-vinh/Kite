import AppKit
import CoreKit
@testable import Kite
@testable import TerminalKit
import Testing

/// The real terminal view as the app makes it (`AppEnvironment`'s provider, in-memory settings, Option as Meta at its
/// default, left), with every byte it sends towards the PTY recorded (no process runs: the session is never started).
/// Step 50 A7's key-parity table drives it in four places: alone in a window, with its find bar open, and inside the
/// real project window as its terminal tab, shown normally and maximized. The view is the `TerminalGridView` of a
/// `KiteTerminalSession`; bytes come from its `onInput`, the only exit for input bytes.
@MainActor
final class AgentKeyTerminal {
    let session: any TerminalSession
    let view: NSView
    /// The in-memory settings the session reads at each key (Shift-Return's switch, x1a2).
    let store: any SettingsStore
    private var gridBytes: [UInt8] = []

    /// Every byte the view sent towards the shell.
    var sentBytes: [UInt8] {
        gridBytes
    }

    init() throws {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        store = environment.settingsStore
        session = Self.makeSession(environment: environment)
        view = try #require(session.view as? NSView)
        let grid = try #require(view as? TerminalGridView)
        let forward = grid.onInput
        grid.onInput = { [weak self] bytes in
            self?.gridBytes += bytes
            forward?(bytes)
        }
    }

    /// Opens the view's find bar (the menu's Find… action), then gives the keyboard back to the terminal view.
    func openFindBarKeepingTerminalFocus(in window: NSWindow) {
        view.performTextFinderAction(TextFinderCommand.sender(for: .showFindInterface))
        #expect(window.makeFirstResponder(view))
    }

    /// Whether the find bar is shown: a visible text field (its search field) inside the terminal view.
    var showsFindBar: Bool {
        var pending = view.subviews
        while !pending.isEmpty {
            let next = pending.removeFirst()
            if next is NSTextField, !next.isHiddenOrHasHiddenAncestor {
                return true
            }
            pending += next.subviews
        }
        return false
    }

    private static func makeSession(environment: AppEnvironment) -> any TerminalSession {
        environment.terminalSessionProvider.makeSession(configuration: TerminalConfiguration(
            workingDirectory: FileManager.default.temporaryDirectory,
            shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
            fontName: "Menlo",
            fontSize: 13
        ))
    }
}
