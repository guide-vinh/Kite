import CoreKit
import Darwin
import Foundation
@testable import TerminalKit

/// Waits for a real SwiftTerm session's foreground activity, and on a timeout says what was seen instead (brief
/// 50-peer-x2b item 4): the last activity, how many looks and how long, the shell pid, the pty's foreground group and
/// the last screen rows. The screen is the test's own `sh` in a temp HOME, never the user's.
@MainActor
enum SwiftTermActivityWait {
    struct Outcome {
        let matched: Bool
        let detail: String
    }

    private static let screenRowsShown = 6

    /// Looks at most `TerminalTestSupport.pollLimit` times (the waiter's own turns, as
    /// `TerminalTestSupport.waitUntil`).
    static func wait(
        for expected: TerminalForegroundActivity, of session: SwiftTermSession
    ) async throws -> Outcome {
        let clock = ContinuousClock()
        let start = clock.now
        var last = await session.foregroundActivity()
        var looks = 1
        while last != expected, looks <= TerminalTestSupport.pollLimit {
            try await Task.sleep(for: TerminalTestSupport.pollInterval)
            last = await session.foregroundActivity()
            looks += 1
        }
        let elapsed = clock.now - start
        guard last != expected else {
            return Outcome(matched: true, detail: "")
        }
        return Outcome(matched: false, detail: describe(session, last: last, looks: looks, elapsed: elapsed))
    }

    private static func describe(
        _ session: SwiftTermSession, last: TerminalForegroundActivity, looks: Int, elapsed: Duration
    ) -> String {
        let shellPID: pid_t = if case let .running(pid) = session.state {
            pid
        } else {
            -1
        }
        let master = session.terminalView.process?.childfd ?? -1
        let group = master >= 0 ? tcgetpgrp(master) : -1
        let names = group > 0 ? LibprocForegroundProcessInspector.processes(inGroup: group).names : []
        let terminal = session.terminalView.getTerminal()
        let rows = (0 ..< terminal.rows).map { row in
            String((0 ..< terminal.cols).map { terminal.getCharacter(col: $0, row: row) ?? " " })
                .trimmingCharacters(in: .whitespaces)
        }.filter { !$0.isEmpty }.suffix(screenRowsShown)
        return "last \(last), \(looks) looks in \(elapsed), shell pid \(shellPID), foreground group \(group) "
            + "\(names), screen: \(rows.joined(separator: " | "))"
    }
}
