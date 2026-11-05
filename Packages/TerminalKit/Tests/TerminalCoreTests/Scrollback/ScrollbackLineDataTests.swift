@testable import TerminalCore
import Testing

/// Round B3 of brief T17: `TerminalScrollbackLineData` packs a line's scalars (1, 2 or 4 bytes each, the narrowest
/// that holds them), per-cell parts and style runs (10 bytes each without an underline colour, else 14) into one
/// byte array; reads out of range give defaults; the line's byte estimate stays at or above the stored bytes plus
/// one array header.
struct ScrollbackLineDataTests {
    private static let red = TerminalStyle(foreground: .rgb(red: 200, green: 10, blue: 20))
    private static let blue = TerminalStyle(background: .indexed(4), underline: .curly, attributes: [.bold])

    @Test(arguments: [
        ("abc", 1), ("caf\u{E9}\u{FF}", 1), ("\u{100}a", 2), ("ặ中\u{FFFF}", 2), ("a\u{10000}", 4), ("😀x", 4),
    ])
    func scalarsUseTheNarrowestWidth(text: String, width: Int) {
        let scalars = ContiguousArray(text.unicodeScalars)
        let data = TerminalScrollbackLineData(scalars: scalars, starts: [], widths: [], runs: [])
        #expect(Int(data.scalarWidth) == width)
        #expect(data.bytes.count == scalars.count * width)
        #expect((0 ..< scalars.count).map { data.scalar(at: $0) } == Array(scalars))
    }

    @Test func allPartsRoundTripFromOneArray() {
        let scalars = ContiguousArray("e\u{301}中ặ".unicodeScalars)
        let starts: ContiguousArray<UInt16> = [0, 2, 3, 3]
        let widths: ContiguousArray<TerminalCellWidth> = [.narrow, .wideHead, .wideTail, .narrow]
        let runs: ContiguousArray<TerminalStyleRun> = [
            TerminalStyleRun(start: 0, style: .default),
            TerminalStyleRun(start: 1, style: Self.red),
            TerminalStyleRun(start: 3, style: Self.blue),
        ]
        let data = TerminalScrollbackLineData(scalars: scalars, starts: starts, widths: widths, runs: runs)
        #expect(data.scalarCount == 4 && data.cellCount == 4 && data.styleRunCount == 3)
        #expect(Int(data.runSize) == TerminalCompactStyleRun.size)
        #expect(data.bytes.count == 4 * 2 + 4 * 2 + 4 + 3 * TerminalCompactStyleRun.size)
        #expect((0 ..< 4).map { data.scalar(at: $0) } == Array(scalars))
        #expect((0 ..< 4).map { UInt16(data.scalarStart(ofCell: $0)) } == Array(starts))
        #expect((0 ..< 4).map { data.width(ofCell: $0) } == Array(widths))
        #expect((0 ..< 3).map { data.styleRun(at: $0) } == Array(runs))
        #expect((0 ..< 3).map { data.styleRunStart(at: $0) } == [0, 1, 3])
    }

    @Test func oneRunWithAnUnderlineColourStoresEveryRunInFull() {
        let underlined = TerminalStyle(underlineColor: .rgb(red: 1, green: 2, blue: 3), underline: .double)
        let runs: ContiguousArray<TerminalStyleRun> = [
            TerminalStyleRun(start: 0, style: Self.red),
            TerminalStyleRun(start: 2, style: underlined),
            TerminalStyleRun(start: 3, style: Self.blue),
        ]
        let data = TerminalScrollbackLineData(
            scalars: ContiguousArray("abcd".unicodeScalars),
            starts: [],
            widths: [],
            runs: runs
        )
        #expect(Int(data.runSize) == MemoryLayout<TerminalStyleRun>.stride)
        #expect(data.bytes.count == 4 + 3 * MemoryLayout<TerminalStyleRun>.stride)
        #expect((0 ..< 3).map { data.styleRun(at: $0) } == Array(runs))
        #expect((0 ..< 3).map { data.styleRunStart(at: $0) } == [0, 2, 3])
    }

    @Test func compactRunsKeepTheLastColumn() {
        let start = UInt16(TerminalLimits.maxColumns - 1)
        let run = TerminalStyleRun(start: start, style: Self.blue)
        #expect(TerminalCompactStyleRun.fits(run))
        #expect(TerminalCompactStyleRun(run).run == run)
        #expect(!TerminalCompactStyleRun.fits(TerminalStyleRun(
            start: UInt16(TerminalLimits.maxColumns),
            style: Self.blue
        )))
    }

    @Test func readsOutOfRangeGiveDefaults() {
        let data = TerminalScrollbackLineData(
            scalars: ContiguousArray("ab".unicodeScalars),
            starts: [],
            widths: [],
            runs: [TerminalStyleRun(start: 0, style: Self.red)]
        )
        for index in [-1, 2, Int.max] {
            #expect(data.scalar(at: index) == TerminalCell.blankScalar)
            #expect(data.scalarStart(ofCell: index) == 0)
            #expect(data.width(ofCell: index) == .narrow)
        }
        #expect(data.styleRun(at: 1) == nil && data.styleRun(at: -1) == nil)
        #expect(data.styleRunStart(at: 1) == 0)
        let empty = TerminalScrollbackLineData()
        #expect(empty.bytes.isEmpty && empty.scalar(at: 0) == TerminalCell.blankScalar && empty.styleRun(at: 0) == nil)
    }

    @Test func equalPartsGiveEqualDataAndDifferentPartsDo() {
        let first = TerminalScrollbackLineData(
            scalars: ContiguousArray("ab".unicodeScalars),
            starts: [],
            widths: [],
            runs: []
        )
        let same = TerminalScrollbackLineData(
            scalars: ContiguousArray("ab".unicodeScalars),
            starts: [],
            widths: [],
            runs: []
        )
        let other = TerminalScrollbackLineData(
            scalars: ContiguousArray("ac".unicodeScalars),
            starts: [],
            widths: [],
            runs: []
        )
        #expect(first == same && first != other)
    }

    @Test(arguments: ["plain line", "caf\u{E9} ặ 中文 e\u{301} 😀", "\u{1B}[38;2;1;2;3mab\u{1B}[4:3mcd\u{1B}[m ef"])
    func estimateIsAtLeastTheStoredBytes(input: String) {
        var emulator = TerminalEmulator(columns: 40, rows: 1)
        emulator.feed(Array(input.utf8) + ScreenInput.crlf)
        let line = emulator.scrollbackLine(at: 0)
        let stored = MemoryLayout<TerminalScrollbackLine>.stride + TerminalScrollbackLine.arrayBufferOverheadBytes
            + line.data.bytes.count
        #expect(line.byteEstimate >= stored)
        #expect(line.data.bytes.count > 0)
    }
}
