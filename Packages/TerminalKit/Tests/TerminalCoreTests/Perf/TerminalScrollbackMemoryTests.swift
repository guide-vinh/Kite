import Foundation
@testable import TerminalCore
import Testing

/// M7, TE-PERF-04 (brief T17): 10 000 full 200-column scrollback rows, plain ASCII and the worst case (every cell
/// its own truecolor foreground and background). Reports the scrollback's own byte count and the `phys_footprint`
/// delta from before the emulator was created to after it was filled, in MiB, and whether the byte count stayed
/// within `TerminalLimits.maxScrollbackBytes`. Rows are generated and fed one at a time, so the input does not sit
/// in memory. 3 runs per case, a fresh emulator each. Every emulator is kept alive until both cases are done, so no
/// run reuses memory an earlier run freed (malloc keeps freed pages, which would hide a later run's growth).
@Suite(.serialized, .enabled(if: CorePerfReport.isEnabled, CorePerfReport.disabledComment))
struct TerminalScrollbackMemoryTests {
    static let columns = 200
    static let rows = 50
    static let scrollbackLines = TerminalDefaults.scrollbackLines
    private static let letters = Array("abcdefghijklmnopqrstuvwxyz".utf8)
    private static let lineEnd = Array("\r\n".utf8)
    private static let channel = 256

    @Test func plainAndEveryCellStyledRows() throws {
        var kept: [TerminalEmulator] = []
        try kept += measure("memory-plain", row: Self.plainRow)
        try kept += measure("memory-styled", row: Self.styledRow)
        withExtendedLifetime(kept) {}
    }

    private static func plainRow(_ row: Int) -> [UInt8] {
        (0 ..< columns).map { letters[($0 + row) % letters.count] } + lineEnd
    }

    /// Every cell: its own truecolor foreground and background (from the cell's number), then a letter.
    private static func styledRow(_ row: Int) -> [UInt8] {
        var bytes: [UInt8] = []
        for column in 0 ..< columns {
            let cell = row * columns + column
            let red = cell % channel, green = (cell / channel) % channel, blue = (cell / channel / channel) % channel
            bytes += Array("\u{1B}[38;2;\(red);\(green);\(blue);48;2;\(blue);\(red);\(green)m".utf8)
            bytes.append(letters[column % letters.count])
        }
        return bytes + Array("\u{1B}[0m".utf8) + lineEnd
    }

    /// Returns the filled emulators, for the caller to keep alive.
    private func measure(_ metric: String, row: (Int) -> [UInt8]) throws -> [TerminalEmulator] {
        var emulators: [TerminalEmulator] = []
        var engineMiB: [Double] = []
        var footprintMiB: [Double] = []
        for run in 1 ... CorePerfReport.runs {
            let before = try #require(CorePerfFootprint.bytes())
            var emulator = TerminalEmulator(
                columns: Self.columns, rows: Self.rows, scrollbackLines: Self.scrollbackLines
            )
            for index in 0 ..< Self.scrollbackLines + Self.rows {
                emulator.feed(row(index))
            }
            let after = try #require(CorePerfFootprint.bytes())
            let byteCount = emulator.screen.scrollback.byteCount
            let engine = Double(byteCount) / CorePerfReport.bytesPerMebibyte
            let footprint = (Double(after) - Double(before)) / CorePerfReport.bytesPerMebibyte
            CorePerfReport.run(metric, run: run, [
                ("engine-mib", engine), ("footprint-delta-mib", footprint),
                ("scrollback-lines", Double(emulator.scrollbackCount)),
                ("within-cap", byteCount <= TerminalLimits.maxScrollbackBytes ? 1 : 0),
            ])
            engineMiB.append(engine)
            footprintMiB.append(footprint)
            emulators.append(emulator)
        }
        let note = "\(Self.scrollbackLines) rows x \(Self.columns) columns"
        CorePerfReport.summary("\(metric)-engine", unit: "MiB", values: engineMiB, note: note)
        CorePerfReport.summary("\(metric)-footprint-delta", unit: "MiB", values: footprintMiB, note: note)
        return emulators
    }
}
