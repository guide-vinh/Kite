import AppKit
import CoreKit
@testable import Kite
@testable import TerminalKit
import Testing

/// The real terminal view of `engine` as the app makes it (`AppEnvironment`'s engine switch, in-memory settings, Option
/// as Meta at its default, left), with every byte it sends towards the PTY recorded (no process runs: the session is
/// never started). Step 50 A7's key-parity table drives it in four places: alone in a window, with its find bar open,
/// and inside the real project window as its terminal tab, shown normally and maximized.
/// - `.swiftTerm`: `KiteTerminalView` of a `SwiftTermSession`; its delegate proxy forwards `send` to a recorder instead
///   of the view (the view would write to the unstarted process).
/// - `.kite`: `TerminalGridView` of a `KiteTerminalSession`; bytes from its `onInput`, the only exit for input bytes.
@MainActor
final class AgentKeyTerminal {
    let engine: TerminalEngineChoice
    let session: any TerminalSession
    let view: NSView
    /// The in-memory settings the session reads at each key (Shift-Return's switch, x1a2).
    let store: any SettingsStore
    private let recorder = RecordingTerminalDelegate()
    private var gridBytes: [UInt8] = []

    /// Every byte the view sent towards the shell.
    var sentBytes: [UInt8] {
        engine == .swiftTerm ? recorder.sentBytes : gridBytes
    }

    init(engine: TerminalEngineChoice) throws {
        self.engine = engine
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        store = environment.settingsStore
        session = Self.makeSession(engine: engine, environment: environment)
        view = try #require(session.view as? NSView)
        switch engine {
        case .swiftTerm:
            let swiftTerm = try #require(session as? SwiftTermSession)
            swiftTerm.delegateProxy.target = recorder
        case .kite:
            let grid = try #require(view as? TerminalGridView)
            let forward = grid.onInput
            grid.onInput = { [weak self] bytes in
                self?.gridBytes += bytes
                forward?(bytes)
            }
        }
    }

    /// Opens the view's find bar (the menu's Find… action), then gives the keyboard back to the terminal view.
    func openFindBarKeepingTerminalFocus(in window: NSWindow) {
        view.performTextFinderAction(TextFinderCommand.sender(for: .showFindInterface))
        #expect(window.makeFirstResponder(view))
    }

    /// Whether the find bar is shown: a visible text field (each engine's search field) inside the terminal view.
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

    private static func makeSession(
        engine: TerminalEngineChoice, environment: AppEnvironment
    ) -> any TerminalSession {
        let store = environment.settingsStore
        let original = store.value(for: AppSettings.terminalEngine)
        store.set(engine, for: AppSettings.terminalEngine)
        defer { store.set(original, for: AppSettings.terminalEngine) }
        return environment.terminalSessionProvider.makeSession(configuration: TerminalConfiguration(
            workingDirectory: FileManager.default.temporaryDirectory,
            shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
            fontName: "Menlo",
            fontSize: 13
        ))
    }
}
