import Foundation
@testable import TerminalCore
import Testing

/// Brief KE-D item 3, the Kite-only large case: T17 M9's 64 MiB scrollback (`TerminalFindPerformanceTests`
/// `findAtByteCap`: 120 × 40, mixed 120-column `CorePerfLines`, the 100 000-line cap filled until the 64 MiB byte cap
/// drops lines) searched with KE-D's queries: a 5-letter word of the content (`word`, a `CorePerfLines` token) and a
/// 5-letter word that never occurs (`missing`). Time = `TerminalBufferReader` + `TerminalSearch.search` (the reader
/// built inside the clock, as M9), with the app's cap (`capped`) and without (`all`). 3 runs; numbers only.
@Suite(.serialized, .enabled(if: CorePerfReport.isEnabled, CorePerfReport.disabledComment))
struct TerminalFindWordPerformanceTests {
    static let columns = 120
    static let rows = 40
    static let batchLines = 1000
    static let seed: UInt64 = 0x7E17_0009
    static let word = "frame"
    static let missing = "zqxjv"

    @Test func findWordsAtByteCap() throws {
        var lines = CorePerfLines(seed: Self.seed)
        var emulator = TerminalEmulator(
            columns: Self.columns, rows: Self.rows, scrollbackLines: TerminalDefaults.maxScrollbackLines
        )
        var fed = 0
        while fed < TerminalDefaults.maxScrollbackLines + Self.rows, !Self.dropsLines(emulator, fed: fed) {
            for _ in 0 ..< Self.batchLines {
                emulator.feed(lines.line(columns: Self.columns))
            }
            fed += Self.batchLines
        }
        try #require(Self.dropsLines(emulator, fed: fed), "64 MiB not reached with \(fed) lines")
        CorePerfReport.run("find-word-cap-fill", run: 1, [
            ("scrollback-lines", Double(emulator.scrollbackCount)),
            ("engine-mib", Double(emulator.screen.scrollback.byteCount) / CorePerfReport.bytesPerMebibyte),
        ])
        for (name, query) in [("word", Self.word), ("missing", Self.missing)] {
            for (variant, cap) in [("capped", TerminalLimits.maxFindMatches), ("all", Int.max)] {
                Self.measure(emulator, query: query, cap: cap, metric: "find-word-cap-\(name)-\(variant)")
            }
        }
    }

    /// The byte cap dropped lines: fewer lines are kept than scrolled off (the line cap is not reached yet).
    private static func dropsLines(_ emulator: TerminalEmulator, fed: Int) -> Bool {
        fed > rows && emulator.scrollbackCount < min(fed - rows, TerminalDefaults.maxScrollbackLines)
    }

    private static func measure(_ emulator: TerminalEmulator, query: String, cap: Int, metric: String) {
        var times: [Double] = []
        var matches = 0
        for run in 1 ... CorePerfReport.runs {
            var result = TerminalSearchResult.empty
            let elapsed = ContinuousClock().measure {
                result = TerminalSearch.search(
                    query: query,
                    in: TerminalBufferReader(screen: emulator.screen),
                    cap: cap
                )
            }
            matches = result.matches.count
            times.append(CorePerfReport.milliseconds(elapsed))
            CorePerfReport.run(metric, run: run, [
                ("ms", CorePerfReport.milliseconds(elapsed)), ("matches", Double(matches)),
                ("truncated", result.isTruncated ? 1 : 0),
            ])
        }
        let note = "\(emulator.scrollbackCount) scrollback lines + \(rows) rows, \(matches) matches"
        CorePerfReport.summary(metric, unit: "ms", values: times, note: note)
    }
}
