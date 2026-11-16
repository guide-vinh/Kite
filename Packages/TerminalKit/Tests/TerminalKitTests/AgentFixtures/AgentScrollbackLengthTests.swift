import TerminalCore
@testable import TerminalKit
import Testing

/// Step 50 X1b, A12: how many lines of a long Claude-style transcript each engine keeps with the scrollback the app
/// gives it today. The plan (§7.2 A12) takes `TerminalDefaults.scrollbackLines` as the default on both engines;
/// the SwiftTerm session follows a `TerminalScrollbackLength`, as the app's provider makes it (before the fix it kept
/// SwiftTerm's own 500 lines).
@MainActor
struct AgentScrollbackLengthTests {
    static let overfill = 200
    static let chunkLines = 500

    @Test(arguments: AgentEngineKind.allCases)
    func longTranscriptKeepsTheDefaultScrollback(kind: AgentEngineKind) async throws {
        let engine = try AgentEngines.make(
            kind, columns: ClaudeStyleTranscript.columns, rows: ClaudeStyleTranscript.rows
        )
        let total = TerminalDefaults.scrollbackLines + ClaudeStyleTranscript.rows + Self.overfill
        for start in stride(from: 0, to: total, by: Self.chunkLines) {
            engine.output(ClaudeStyleTranscript.chunk(start ..< min(start + Self.chunkLines, total)))
            await Task.yield() // Lets other main-actor work run between chunks, as the pty reader would.
        }
        let kept = engine.scrollbackRows.count
        AgentReport.line("scrollback-length", ["engine": kind.rawValue], ["lines-kept": Double(kept)])
        withKnownIssue("\(kind) keeps \(kept) lines, not \(TerminalDefaults.scrollbackLines)") {
            #expect(kept == TerminalDefaults.scrollbackLines)
        } when: {
            AgentKnownIssues.scrollbackLength.contains(kind)
        }
    }
}
