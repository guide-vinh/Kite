import Foundation
@testable import TerminalKit
import Testing

/// Step 50 X1b, A12 (opt-in, `KITE_PERF_TESTS=1`): memory one tab adds with a long Claude-style transcript
/// (`ClaudeStyleTranscript`, 120 × 40) at 20,000 and 50,000 lines of scrollback, on each engine (Supervisor rule:
/// 50,000 only if under about 50 MB extra per tab on both engines, else 20,000).
///
/// How: this process's `phys_footprint` (`TermPerfFootprint`, what Activity Monitor shows) read (1) before the tab
/// (engine and real view in its window) is made, (2) after it is made and drawn once, (3) after the transcript filled
/// the scrollback (`lines + rows + overfill` lines, fed in chunks through the real output path) and the view drew
/// again. `transcript-mb` = (3) − (2), the scrollback's cost; `tab-mb` = (3) − (1). Every tab stays alive until the
/// suite ends, so no measurement reuses pages an earlier one freed. Serialized: the footprint is process-wide; run
/// the suite alone (`swift test --filter AgentScrollbackMemoryTests`).
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct AgentScrollbackMemoryTests {
    static let scrollbackSizes = [20000, 50000]
    static let overfill = 1000
    static let chunkLines = 500
    static let budgetMegabytes = 50.0

    private static var kept: [any AgentTestEngine] = []

    private static func megabytes(_ from: UInt64, _ to: UInt64) -> Double {
        (Double(to) - Double(from)) / TermPerfReport.bytesPerMegabyte
    }

    @Test(arguments: AgentEngineKind.allCases)
    func transcriptMemoryPerTab(kind: AgentEngineKind) throws {
        for lines in Self.scrollbackSizes {
            let before = try #require(TermPerfFootprint.bytes())
            let engine = try AgentEngines.make(
                kind, columns: ClaudeStyleTranscript.columns, rows: ClaudeStyleTranscript.rows, scrollbackLines: lines
            )
            let drawer = try AgentFrameDrawer(engine)
            drawer.draw(full: true)
            let made = try #require(TermPerfFootprint.bytes())
            let total = lines + ClaudeStyleTranscript.rows + Self.overfill
            for start in stride(from: 0, to: total, by: Self.chunkLines) {
                engine.output(ClaudeStyleTranscript.chunk(start ..< min(start + Self.chunkLines, total)))
            }
            drawer.draw(full: true)
            let filled = try #require(TermPerfFootprint.bytes())
            let kept = engine.scrollbackRows.count
            let transcript = Self.megabytes(made, filled)
            AgentReport.line("memory", ["engine": kind.rawValue, "scrollback": "\(lines)"], [
                "transcript-mb": transcript, "tab-mb": Self.megabytes(before, filled),
                "empty-tab-mb": Self.megabytes(before, made), "lines-kept": Double(kept),
            ])
            #expect(kept > 0)
            Self.kept.append(engine)
        }
    }
}
