import AppKit
import CoreKit
@testable import Kite
@testable import TerminalKit
import Testing

/// A window whose first responder is the real terminal view of `engine`, recording every byte the view would send to
/// the shell (no process runs: the session is never started).
/// - `.swiftTerm`: SwiftTerm's view (`HostedTerminalWindow`), bytes from its delegate.
/// - `.kite`: the `TerminalGridView` of a `KiteTerminalSession` made by the app's own engine switch: an under-test
///   `AppEnvironment` (in-memory settings) gets `terminal.engine = .kite` and the given `terminal.optionAsMeta` for
///   this one session, then both settings are put back. Bytes are taken from the view's `onInput`, the only exit for
///   input bytes, which still forwards them to the session.
@MainActor
final class HostedEngineTerminal {
    /// The keyboard protocol state the program asked for, as its push sequence (fed into the terminal first).
    enum KeyboardMode: CaseIterable, CustomStringConvertible {
        case legacy
        /// Every kitty progressive enhancement (`CSI > 31 u`), as in TerminalKit's `kittyThirtyOne`.
        case kittyThirtyOne

        var pushSequence: String? {
            switch self {
            case .legacy: nil
            case .kittyThirtyOne: "\u{1B}[>31u"
            }
        }

        var description: String {
            switch self {
            case .legacy: "legacy"
            case .kittyThirtyOne: "kitty 31"
            }
        }
    }

    let window: NSWindow
    let view: NSView
    private let swiftTerm: HostedTerminalWindow?
    /// Keeps the Kite session (and so the view's callbacks) alive for the test.
    private let session: (any TerminalSession)?
    private var gridBytes: [UInt8] = []

    /// The Kite session behind the view (`.kite` only; G7's hosted jump test calls it as the App's menu does).
    var kiteSession: KiteTerminalSession? {
        session as? KiteTerminalSession
    }

    /// Every byte the view sent towards the shell.
    var sentBytes: [UInt8] {
        swiftTerm?.delegate.sentBytes ?? gridBytes
    }

    init(
        engine: TerminalEngineChoice,
        optionAsMeta: KiteOptionAsMeta = .left,
        mode: KeyboardMode = .legacy
    ) throws {
        switch engine {
        case .swiftTerm:
            let hosted = HostedTerminalWindow()
            swiftTerm = hosted
            session = nil
            window = hosted.window
            view = hosted.view
            if let push = mode.pushSequence {
                hosted.view.feed(text: push)
            }
        case .kite:
            let made = try Self.kiteSession(optionAsMeta: optionAsMeta)
            let grid = try #require(made.view as? TerminalGridView)
            #expect(grid.optionAsMeta == optionAsMeta.coreValue, "the session read the setting")
            swiftTerm = nil
            session = made
            view = grid
            window = Self.window(hosting: grid)
            record(grid)
            if let push = mode.pushSequence {
                grid.engine.feed(Array(push.utf8))
            }
        }
    }

    /// A window with `view` as its content view and first responder.
    private static func window(hosting view: NSView) -> NSWindow {
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        view.frame = frame
        window.contentView = view
        #expect(window.makeFirstResponder(view))
        return window
    }

    /// Records every byte `grid` sends, still forwarding it to the session.
    private func record(_ grid: TerminalGridView) {
        let forward = grid.onInput
        grid.onInput = { [weak self] bytes in
            self?.gridBytes += bytes
            forward?(bytes)
        }
    }

    private static let frame = NSRect(x: 0, y: 0, width: 480, height: 240)

    /// A Kite session from the app's engine switch, with the engine and Option-as-Meta settings switched in memory for
    /// this one `makeSession` and restored after.
    private static func kiteSession(optionAsMeta: KiteOptionAsMeta) throws -> any TerminalSession {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        let store = environment.settingsStore
        let engine = store.value(for: AppSettings.terminalEngine)
        let meta = store.value(for: AppSettings.terminalOptionAsMeta)
        store.set(.kite, for: AppSettings.terminalEngine)
        store.set(optionAsMeta, for: AppSettings.terminalOptionAsMeta)
        defer {
            store.set(engine, for: AppSettings.terminalEngine)
            store.set(meta, for: AppSettings.terminalOptionAsMeta)
        }
        let session = environment.terminalSessionProvider.makeSession(configuration: TerminalConfiguration(
            workingDirectory: FileManager.default.temporaryDirectory,
            shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
            fontName: "Menlo",
            fontSize: 13
        ))
        #expect(session is KiteTerminalSession)
        return session
    }
}
