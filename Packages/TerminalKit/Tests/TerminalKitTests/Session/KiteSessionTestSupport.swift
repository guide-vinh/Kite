import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Builds `KiteTerminalSession`s for tests: the system `sh` (found on the system default PATH) in a fresh temp HOME,
/// no rc files (`TerminalTestSupport.isolatedConfiguration`), and reads the screen through the real view.
@MainActor
enum KiteSessionTestSupport {
    /// A view frame large enough for 80 × 24 cells at the test font, so the grid is computed from a real frame.
    static let viewSize = NSSize(width: 900, height: 420)

    static func makeSession(
        _ configuration: TerminalConfiguration,
        options: KiteTerminalOptions = .default,
        seams: KiteTerminalSeams = KiteTerminalSeams(),
        pasteboard: NSPasteboard = .general
    ) -> KiteTerminalSession {
        let session = KiteTerminalSession(
            configuration: configuration,
            options: options,
            logger: TerminalTestSupport.logger,
            locale: Locale(identifier: "en_US"),
            foregroundInspector: LibprocForegroundProcessInspector(),
            seams: seams,
            pasteboard: pasteboard
        )
        ScrollerStylePin.pin(session.gridView)
        return session
    }

    /// A session on the system `sh` in `directory` (not started).
    static func shellSession(
        in directory: URL,
        options: KiteTerminalOptions = .default,
        seams: KiteTerminalSeams = KiteTerminalSeams()
    ) throws -> KiteTerminalSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        return makeSession(configuration, options: options, seams: seams)
    }

    /// Starts `session` and waits until the spawn returned (the session left `.starting`), then requires `.running`.
    /// The wait follows the session's own state change, without a deadline (`ObservedChange`): the spawn's result
    /// reaches the session on the main actor, which other tests may keep busy for longer than any fixed budget.
    static func startAndWait(_ session: KiteTerminalSession) async throws {
        try session.start()
        let settled = await ObservedChange.wait { session.state != .starting }
        try #require(settled && session.state == .running, "state: \(session.state)")
    }

    /// Types `line` + Return through the view's only input exit (`TerminalGridView.send` → `onInput` → PTY).
    static func type(_ line: String, into session: KiteTerminalSession) {
        session.gridView.send(Array((line + "\r").utf8))
    }

    /// The screen as the view holds it after taking the pending frame, one string per row.
    static func screenLines(of view: TerminalGridView) -> [String] {
        view.renderNextFrame()
        return view.rows.map { renderRow in
            renderRow.row.cells.map { renderRow.row.text(of: $0) }.joined()
        }
    }

    static func screenText(of session: KiteTerminalSession) -> String {
        screenLines(of: session.gridView).joined(separator: "\n")
    }

    /// Waits until the screen shows `marker`.
    static func waitForScreen(_ marker: String, in session: KiteTerminalSession) async throws -> Bool {
        try await TerminalTestSupport.waitUntil { screenText(of: session).contains(marker) }
    }

    /// Polls `foregroundActivity()` until `matches` accepts it, at most `TerminalTestSupport.pollLimit` looks (a
    /// budget of the waiter's own turns on the main actor, as in `TerminalTestSupport.waitUntil`).
    static func waitForActivity(
        of session: KiteTerminalSession,
        _ matches: (TerminalForegroundActivity) -> Bool
    ) async throws -> Bool {
        for _ in 0 ..< TerminalTestSupport.pollLimit {
            if await matches(session.foregroundActivity()) {
                return true
            }
            try await Task.sleep(for: TerminalTestSupport.pollInterval)
        }
        return await matches(session.foregroundActivity())
    }

    /// Waits until `sleep` is the foreground process of the session's terminal.
    static func waitForSleep(in session: KiteTerminalSession) async throws -> Bool {
        try await waitForActivity(of: session) { activity in
            guard case let .running(names, _, _) = activity else {
                return false
            }
            return names.contains("sleep")
        }
    }

    /// The PID of the session's shell once the spawn returned.
    static func pid(of session: KiteTerminalSession) throws -> pid_t {
        try #require(session.terminal?.pid)
    }
}
