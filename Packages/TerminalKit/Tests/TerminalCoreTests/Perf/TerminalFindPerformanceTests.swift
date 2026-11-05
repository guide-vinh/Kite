import Foundation
@testable import TerminalCore
import Testing

/// M9 (brief T17): the find bar's search (`TerminalSearch.search` over a `TerminalBufferReader`) at 120 × 40 with
/// mixed 120-column lines (`CorePerfLines`). Three queries: one that never matches, one that matches once, one in
/// every tenth line (about 1 000 matches). (1) the default 10 000-line scrollback, full; (2) the largest line cap
/// (100 000) filled until the 64 MiB byte cap drops lines. 3 runs per query; the reader is built inside the clock.
@Suite(.serialized, .enabled(if: CorePerfReport.isEnabled, CorePerfReport.disabledComment))
struct TerminalFindPerformanceTests {
    static let columns = 120
    static let rows = 40
    static let manyEvery = 10
    static let batchLines = 1000
    static let seed: UInt64 = 0x7E17_0009
    static let missingQuery = "zzkitemissingzz"
    static let uniqueQuery = "kiteuniquemark"
    static let manyQuery = "kiteneedle"

    @Test func findInDefaultScrollback() {
        var lines = CorePerfLines(seed: Self.seed)
        let lineCount = TerminalDefaults.scrollbackLines + Self.rows
        var emulator = TerminalEmulator(
            columns: Self.columns, rows: Self.rows, scrollbackLines: TerminalDefaults.scrollbackLines
        )
        for index in 0 ..< lineCount {
            emulator.feed(Self.line(index, unique: lineCount / 2, &lines))
        }
        Self.measureQueries(emulator, prefix: "find-10k")
    }

    @Test func findAtByteCap() {
        var lines = CorePerfLines(seed: Self.seed)
        var emulator = TerminalEmulator(
            columns: Self.columns, rows: Self.rows, scrollbackLines: TerminalDefaults.maxScrollbackLines
        )
        var fed = 0
        while fed < TerminalDefaults.maxScrollbackLines + Self.rows, !Self.dropsLines(emulator, fed: fed) {
            for index in fed ..< fed + Self.batchLines {
                emulator.feed(Self.line(index, unique: nil, &lines))
            }
            fed += Self.batchLines
        }
        guard Self.dropsLines(emulator, fed: fed) else {
            CorePerfReport.notMeasured("find-cap", reason: "64 MiB not reached with \(fed) lines")
            return
        }
        emulator.feed(Self.line(0, unique: 0, &lines))
        CorePerfReport.run("find-cap-fill", run: 1, [
            ("scrollback-lines", Double(emulator.scrollbackCount)),
            ("engine-mib", Double(emulator.screen.scrollback.byteCount) / CorePerfReport.bytesPerMebibyte),
        ])
        Self.measureQueries(emulator, prefix: "find-cap")
    }

    /// The byte cap dropped lines: fewer lines are kept than scrolled off (the line cap is not reached yet).
    private static func dropsLines(_ emulator: TerminalEmulator, fed: Int) -> Bool {
        fed > rows && emulator.scrollbackCount < min(fed - rows, TerminalDefaults.maxScrollbackLines)
    }

    /// Line `index`: the unique mark on line `unique`, the frequent one on every `manyEvery`-th line.
    private static func line(_ index: Int, unique: Int?, _ lines: inout CorePerfLines) -> [UInt8] {
        let needle = index == unique ? uniqueQuery : index.isMultiple(of: manyEvery) ? manyQuery : nil
        return lines.line(columns: columns, needle: needle)
    }

    private static func measureQueries(_ emulator: TerminalEmulator, prefix: String) {
        let queries = [("none", missingQuery), ("one", uniqueQuery), ("many", manyQuery)]
        for (name, query) in queries {
            var times: [Double] = []
            var matches = 0
            for run in 1 ... CorePerfReport.runs {
                let clock = ContinuousClock()
                var result = TerminalSearchResult.empty
                let elapsed = clock.measure {
                    result = TerminalSearch.search(query: query, in: TerminalBufferReader(screen: emulator.screen))
                }
                matches = result.matches.count
                CorePerfReport.run("\(prefix)-\(name)", run: run, [
                    ("ms", CorePerfReport.milliseconds(elapsed)), ("matches", Double(matches)),
                ])
                times.append(CorePerfReport.milliseconds(elapsed))
            }
            let note = "\(emulator.scrollbackCount) scrollback lines + \(rows) rows, \(matches) matches"
            CorePerfReport.summary("\(prefix)-\(name)", unit: "ms", values: times, note: note)
        }
    }
}
