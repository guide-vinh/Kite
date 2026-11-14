import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The REAL SwiftTerm session view (`SwiftTermSession.terminalView`, never started: no shell) in a window whose key
/// state the test sets, as first responder, with Reduce Motion read from `reduceMotion` and announced on a private
/// centre (never the system's). Output goes through the view's own `dataReceived(slice:)`, the path a shell's output
/// takes.
@MainActor
final class SwiftTermCursorHarness {
    static let frame = NSRect(x: 0, y: 0, width: 640, height: 240)
    static let prompt = "% "
    /// Longer than SwiftTerm's display throttle (one 60 Hz frame, `queuePendingDisplay`): the caret moves and takes the
    /// cell under it only in that deferred display pass.
    static let displayPass: Duration = .milliseconds(60)

    let session: SwiftTermSession
    let view: KiteTerminalView
    let window: SettableKeyWindow
    let reduceMotion = ReduceMotionSetting()
    let notifications = NotificationCenter()

    /// A harness whose view shows `prompt` after SwiftTerm's display pass.
    static func make(
        cursor: TerminalCursorSetting = .default, reduceMotion isReduceMotionOn: Bool = false
    ) async throws -> SwiftTermCursorHarness {
        let harness = try SwiftTermCursorHarness(cursor: cursor, reduceMotion: isReduceMotionOn)
        try await harness.output(prompt)
        return harness
    }

    private init(cursor: TerminalCursorSetting, reduceMotion isReduceMotionOn: Bool) throws {
        _ = NSApplication.shared
        reduceMotion.isOn = isReduceMotionOn
        let directory = FileManager.default.temporaryDirectory
        let base = try TerminalTestSupport.isolatedConfiguration(directory: directory, shell: nil)
        let configuration = TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: base.fontName, fontSize: base.fontSize, cursor: cursor
        )
        session = TerminalTestSupport.makeSession(configuration)
        let view = session.terminalView
        let setting = reduceMotion
        view.reduceMotion = { setting.isOn }
        view.observeReduceMotion(notifications)
        notifications.post(name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        self.view = view
        window = SettableKeyWindow(frame: Self.frame)
        window.contentView = view
        window.makeFirstResponder(view)
        view.caretColor = SwiftTermCaretProbe.caretColor
    }

    deinit {
        MainActor.assumeIsolated {
            window.contentView = nil
        }
    }

    /// Bytes as the shell's output would arrive, then SwiftTerm's display pass.
    func output(_ text: String) async throws {
        let bytes = Array(text.utf8)
        view.dataReceived(slice: bytes[...])
        try await Task.sleep(for: Self.displayPass)
    }

    /// Turns Reduce Motion on or off and announces it as macOS does.
    func setReduceMotion(_ isOn: Bool) {
        reduceMotion.isOn = isOn
        notifications.post(name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
    }

    /// What the caret draws now (`.unknown` when the probe could not render it, so an expectation shows why).
    var drawn: DrawnCursorShape {
        do {
            return try SwiftTermCaretProbe.shape(in: view)
        } catch {
            return .unknown("probe failed: \(error)")
        }
    }

    var isBlinking: Bool {
        SwiftTermCaretProbe.isBlinking(in: view)
    }
}
