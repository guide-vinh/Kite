import Foundation
@testable import TerminalCore
import Testing

/// M6 (brief T17): reflow with the scrollback full at the default 10 000 lines, 120 × 40, mixed content with
/// soft-wrapped lines (`CorePerfLines`, 20 … 300 columns each); resize 120 → 80 and back 80 → 120, each timed
/// alone. 3 runs, a fresh emulator each (filled before the clock starts). Report only.
@Suite(.serialized, .enabled(if: CorePerfReport.isEnabled, CorePerfReport.disabledComment))
struct TerminalReflowPerformanceTests {
    static let wideColumns = 120
    static let narrowColumns = 80
    static let rows = 40
    static let scrollbackLines = TerminalDefaults.scrollbackLines
    static let lineWidths = 20 ... 300
    static let seed: UInt64 = 0x7E17_0006

    @Test func reflowFullScrollback() {
        var narrowing: [Double] = []
        var widening: [Double] = []
        for run in 1 ... CorePerfReport.runs {
            var emulator = Self.filledEmulator()
            #expect(emulator.scrollbackCount == Self.scrollbackLines)
            let clock = ContinuousClock()
            let toNarrow = clock.measure { emulator.resize(columns: Self.narrowColumns, rows: Self.rows) }
            let narrowCount = emulator.scrollbackCount
            let toWide = clock.measure { emulator.resize(columns: Self.wideColumns, rows: Self.rows) }
            CorePerfReport.run("reflow", run: run, [
                ("120to80-ms", CorePerfReport.milliseconds(toNarrow)),
                ("80to120-ms", CorePerfReport.milliseconds(toWide)),
                ("scrollback-at-80", Double(narrowCount)),
                ("scrollback-at-120", Double(emulator.scrollbackCount)),
            ])
            narrowing.append(CorePerfReport.milliseconds(toNarrow))
            widening.append(CorePerfReport.milliseconds(toWide))
        }
        let note = "\(Self.scrollbackLines) scrollback lines full, \(Self.wideColumns)x\(Self.rows), "
            + "mixed, soft wraps"
        CorePerfReport.summary("reflow-120to80", unit: "ms", values: narrowing, note: note)
        CorePerfReport.summary("reflow-80to120", unit: "ms", values: widening, note: note)
    }

    /// 120 × 40 with the scrollback at its line cap and the screen full.
    private static func filledEmulator() -> TerminalEmulator {
        var emulator = TerminalEmulator(columns: wideColumns, rows: rows, scrollbackLines: scrollbackLines)
        var lines = CorePerfLines(seed: seed)
        while emulator.scrollbackCount < scrollbackLines {
            emulator.feed(lines.line(columns: lines.width(in: lineWidths)))
        }
        for _ in 0 ..< rows {
            emulator.feed(lines.line(columns: lines.width(in: lineWidths)))
        }
        return emulator
    }
}
