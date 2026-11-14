import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Engine: Kite. A `KiteTerminalSession` (never started: no shell) made with `cursor`, its REAL view the first
/// responder of a window whose key state the test sets. Output is fed into the session's engine and taken as the
/// display link would.
@MainActor
final class KiteCursorHarness {
    let session: KiteTerminalSession
    let window: SettableKeyWindow

    var view: TerminalGridView {
        session.gridView
    }

    init(cursor: TerminalCursorSetting = .default) throws {
        _ = NSApplication.shared
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: nil
        )
        let configuration = TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: base.fontName, fontSize: base.fontSize, cursor: cursor
        )
        session = KiteSessionTestSupport.makeSession(configuration)
        window = SettableKeyWindow(frame: NSRect(origin: .zero, size: KiteSessionTestSupport.viewSize))
        window.contentView = session.gridView
        window.makeFirstResponder(session.gridView)
        output(SwiftTermCursorHarness.prompt)
    }

    deinit {
        MainActor.assumeIsolated {
            window.setKey(false) // stops the blink timer
            window.contentView = nil
        }
    }

    /// Output as the shell's would arrive, then one frame.
    func output(_ text: String) {
        session.engine.feed(Array(text.utf8))
        view.renderNextFrame()
    }

    /// The setting changed in Settings: applied to the open session, then one frame.
    func apply(_ cursor: TerminalCursorSetting) {
        session.apply(cursor: cursor)
        view.renderNextFrame()
    }

    /// The emulator's style now (what DECRQSS reports).
    var engineStyle: ScreenCursorStyle {
        session.engine.withState { $0.emulator.cursorStyle }
    }

    /// The shape drawn now (nil: none), and whether it is hollow.
    var drawn: TerminalCursorDrawState? {
        view.cursorDrawState
    }
}
