@testable import TerminalCore
import Testing

/// The scrollback caps (brief T6 item 7, TE-SCR-09, TE-SEC-06): lines and bytes, oldest dropped first, order kept.
struct ScrollbackCapTests {
    private typealias Input = ScreenInput

    /// A one-row emulator where every `CR LF` after a number moves that number into the scrollback.
    private static func pushNumbers(_ range: ClosedRange<Int>, into emulator: inout TerminalEmulator) {
        for number in range {
            emulator.feed(Input.text(String(number)) + Input.crlf)
        }
    }

    private static func text(of line: TerminalScrollbackLine) -> String {
        var text = ""
        for column in 0 ..< line.columns {
            text.unicodeScalars.append(contentsOf: line.characters(at: column))
        }
        return text
    }

    @Test func lineCapKeepsTheNewestLinesInOrder() {
        var emulator = TerminalEmulator(columns: 8, rows: 1, scrollbackLines: 1000)
        Self.pushNumbers(1 ... 5000, into: &emulator)
        #expect(emulator.scrollbackCount == 1000)
        #expect(Self.text(of: emulator.scrollbackLine(at: 0)) == "4001")
        #expect(Self.text(of: emulator.scrollbackLine(at: 999)) == "5000")
        let inOrder = (0 ..< 1000).allSatisfy { Self.text(of: emulator.scrollbackLine(at: $0)) == String(4001 + $0) }
        #expect(inOrder)
    }

    @Test func byteCapHoldsAfterEveryLineAndKeepsTheNewest() {
        let byteCap = 2000
        var emulator = TerminalEmulator(
            columns: 40,
            rows: 1,
            scrollbackLineCap: 1000,
            maxScrollbackBytes: byteCap,
            maxStyles: 16
        )
        var lastCount = 0
        for number in 1 ... 300 {
            // Lines of varying length, some styled, so the per-line estimate varies.
            let width = number % 37 + 1
            let style = number % 3 == 0 ? Input.csi("3\(number % 8)m") : Input.csi("m")
            emulator.feed(style + Input.text(String(repeating: "x", count: width - 1) + "\(number % 10)") + Input.crlf)
            #expect(emulator.screen.scrollback.byteCount <= byteCap)
            lastCount = emulator.scrollbackCount
        }
        #expect(lastCount > 1)
        #expect(lastCount < 300)
        let newest = emulator.scrollbackLine(at: emulator.scrollbackCount - 1)
        #expect(newest.columns == 300 % 37 + 1)
        #expect(Self.text(of: newest).hasSuffix("0"))
        let sum = (0 ..< emulator.scrollbackCount).reduce(0) { $0 + emulator.scrollbackLine(at: $1).byteEstimate }
        #expect(sum == emulator.screen.scrollback.byteCount)
    }

    @Test func lineOverTheByteCapAloneIsNotKept() {
        var scrollback = TerminalScrollback(lineCap: 10, byteCap: 10)
        var row = TerminalRow(columns: 4)
        row.writeNarrow("a", at: 0, styleID: TerminalCell.defaultStyleID)
        scrollback.append(TerminalScrollbackLine(row: row, styles: TerminalStyleTable()))
        #expect(scrollback.count == 0)
        #expect(scrollback.byteCount == 0)
    }

    @Test func ringKeepsOrderAcrossWrapAndGrowth() {
        var scrollback = TerminalScrollback(lineCap: 200, byteCap: Int.max)
        let styles = TerminalStyleTable()
        for number in 0 ..< 500 {
            var row = TerminalRow(columns: 4)
            row.writeNarrow(Unicode.Scalar(UInt8(number % 26) + 0x61), at: 0, styleID: TerminalCell.defaultStyleID)
            scrollback.append(TerminalScrollbackLine(row: row, styles: styles))
            #expect(scrollback.count == min(number + 1, 200))
        }
        let firsts = (0 ..< 200).map { scrollback.line(at: $0).characters(at: 0) }
        let expected = (300 ..< 500).map { [Unicode.Scalar(UInt8($0 % 26) + 0x61)] }
        #expect(firsts == expected)
    }

    @Test func byteEstimateFollowsTheDocumentedFormula() {
        var emulator = TerminalEmulator(columns: 10, rows: 1)
        emulator.feed(Input.csi("31m") + Input.text("ab") + Input.csi("m") + Input.text("ce\u{301}") + Input.crlf)
        let line = emulator.scrollbackLine(at: 0)
        let overhead = TerminalScrollbackLine.arrayBufferOverheadBytes
        let expected = MemoryLayout<TerminalScrollbackLine>.stride
            + overhead + 5 * MemoryLayout<Unicode.Scalar>.stride
            + overhead + 4 * MemoryLayout<UInt16>.stride
            + overhead + 4 * MemoryLayout<TerminalCellWidth>.stride
            + overhead + 2 * MemoryLayout<TerminalStyleRun>.stride
        #expect(line.byteEstimate == expected)
    }
}
