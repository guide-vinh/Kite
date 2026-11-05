import Darwin
import Foundation
@testable import TerminalCore
import Testing

/// Where the M7 worst-case memory goes (brief T17 round B3): the stored types' layouts, the malloc size of one styled
/// scrollback line's allocation, the style table after filling, and the malloc bytes in use against the
/// `phys_footprint` delta; also two harder variants of the M7 worst case (every cell with its own underline colour
/// too, so runs cannot be compact; and every cell an emoji, wide, so scalars take 4 bytes and cells need per-cell
/// parts). Opt-in like the other perf suites; prints numbers only.
@Suite(.serialized, .enabled(if: CorePerfReport.isEnabled, CorePerfReport.disabledComment))
struct ScrollbackMemoryBreakdownTests {
    private static let columns = 200
    private static let rows = 50
    private static let lines = TerminalDefaults.scrollbackLines
    private static let letters = Array("abcdefghijklmnopqrstuvwxyz".utf8)
    private static let channel = 256

    @Test func styledBreakdown() throws {
        CorePerfReport.run("breakdown-layout", run: 1, [
            ("line-stride", Double(MemoryLayout<TerminalScrollbackLine>.stride)),
            ("style-stride", Double(MemoryLayout<TerminalStyle>.stride)),
            ("color-stride", Double(MemoryLayout<TerminalColor>.stride)),
            ("style-run-stride", Double(MemoryLayout<TerminalStyleRun>.stride)),
            ("link-run-stride", Double(MemoryLayout<TerminalLinkRun>.stride)),
            ("cell-stride", Double(MemoryLayout<TerminalCell>.stride)),
        ])
        // The same input without scrollback first: what the screen, the style table and feeding cost on their own.
        var kept = try [Self.fill(scrollbackLines: 0, metric: "breakdown-styled-no-scrollback", row: Self.styledRow)]
        for (name, row) in [("styled", Self.styledRow), ("underlined", Self.underlinedRow), ("emoji", Self.emojiRow)] {
            let emulator = try Self.fill(scrollbackLines: Self.lines, metric: "breakdown-\(name)-total", row: row)
            let scrollback = emulator.screen.scrollback
            let line = scrollback.line(at: scrollback.count / 2)
            CorePerfReport.run("breakdown-\(name)-line", run: 1, Self.lineMallocFields(of: line))
            kept.append(emulator)
        }
        withExtendedLifetime(kept) {}
    }

    /// A fresh emulator keeping `scrollbackLines`, fed `row`s; reports its malloc and footprint deltas.
    private static func fill(scrollbackLines: Int, metric: String, row: (Int) -> [UInt8]) throws -> TerminalEmulator {
        let mallocBefore = mallocInUse()
        let before = try #require(CorePerfFootprint.bytes())
        var emulator = TerminalEmulator(columns: columns, rows: rows, scrollbackLines: scrollbackLines)
        for index in 0 ..< lines + rows {
            emulator.feed(row(index))
        }
        let after = try #require(CorePerfFootprint.bytes())
        let mallocAfter = mallocInUse()
        CorePerfReport.run(metric, run: 1, [
            ("engine-mib", Double(emulator.screen.scrollback.byteCount) / CorePerfReport.bytesPerMebibyte),
            ("malloc-in-use-delta-mib", Double(mallocAfter - mallocBefore) / CorePerfReport.bytesPerMebibyte),
            ("footprint-delta-mib", (Double(after) - Double(before)) / CorePerfReport.bytesPerMebibyte),
            ("style-table-count", Double(emulator.screen.styles.count)),
            ("dropped-styles", Double(emulator.screen.droppedStyleCount)),
        ])
        return emulator
    }

    private static func lineMallocFields(of line: TerminalScrollbackLine) -> [(String, Double)] {
        [
            ("estimate", Double(line.byteEstimate)),
            ("scalars-count", Double(line.data.scalarCount)),
            ("scalar-width", Double(line.data.scalarWidth)),
            ("cell-count", Double(line.data.cellCount)),
            ("style-runs-count", Double(line.data.styleRunCount)),
            ("style-run-size", Double(line.data.runSize)),
            ("data-bytes", Double(line.data.bytes.count)),
            ("data-malloc", Double(mallocSize(of: line.data.bytes))),
            ("link-runs-malloc", Double(mallocSize(of: line.linkRuns))),
        ]
    }

    /// The malloc size of an array's buffer object (its header sits right before the elements); 0 when empty.
    private static func mallocSize(of array: ContiguousArray<some Any>) -> Int {
        guard !array.isEmpty else {
            return 0
        }
        let headerBytes = 32
        return array.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else {
                return 0
            }
            return malloc_size(UnsafeRawPointer(base) - headerBytes)
        }
    }

    private static func mallocInUse() -> Int {
        var stats = malloc_statistics_t()
        malloc_zone_statistics(nil, &stats)
        return Int(stats.size_in_use)
    }

    /// The M7 worst case: every cell its own truecolor foreground and background, then a letter.
    private static func styledRow(_ row: Int) -> [UInt8] {
        cells(row, step: 1) { _, _, _ in "" } character: { letters[$0 % letters.count] }
    }

    /// The M7 worst case plus every cell its own truecolor underline colour (SGR 58) and a curly underline.
    private static func underlinedRow(_ row: Int) -> [UInt8] {
        cells(row, step: 1) { red, green, blue in ";4:3;58;2;\(green);\(blue);\(red)" } character: {
            letters[$0 % letters.count]
        }
    }

    /// The M7 worst case with an emoji (wide, outside the BMP) per two columns.
    private static func emojiRow(_ row: Int) -> [UInt8] {
        cells(row, step: 2) { _, _, _ in "" } character: { _ in nil }
    }

    /// One row of `columns / step` cells, each with its own colours plus `extra` SGR parameters, then
    /// `character(column)` (an emoji when nil).
    private static func cells(
        _ row: Int,
        step: Int,
        extra: (Int, Int, Int) -> String,
        character: (Int) -> UInt8?
    ) -> [UInt8] {
        var bytes: [UInt8] = []
        for column in stride(from: 0, to: columns, by: step) {
            let cell = row * columns + column
            let red = cell % channel, green = (cell / channel) % channel, blue = (cell / channel / channel) % channel
            let sgr = "38;2;\(red);\(green);\(blue);48;2;\(blue);\(red);\(green)" + extra(red, green, blue)
            bytes += Array("\u{1B}[\(sgr)m".utf8)
            bytes += character(column).map { [$0] } ?? Array("\u{1F600}".utf8)
        }
        return bytes + Array("\u{1B}[0m\r\n".utf8)
    }
}
