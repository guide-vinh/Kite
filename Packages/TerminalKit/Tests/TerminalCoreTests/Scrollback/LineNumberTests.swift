@testable import TerminalCore
import Testing

/// Stable absolute line numbers (brief T11 A1): `firstLineNumber` counts the lines dropped from or cleared out of the
/// scrollback, so a line keeps its number while it scrolls and while older lines go.
struct LineNumberTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    @Test func newScreenStartsAtZero() {
        let emulator = Probe.emulator(columns: 8, rows: 3)
        #expect(emulator.screen.firstLineNumber == 0)
        #expect(Probe.reader(emulator).lineRange == 0 ..< 3)
    }

    @Test func lineKeepsItsNumberWhileItScrollsIntoTheScrollback() {
        var emulator = Probe.emulator(columns: 8, rows: 3, Input.numberedRows(3))
        let before = Probe.number(of: "2", in: Probe.reader(emulator))
        #expect(before == 1)
        emulator.feed(Input.crlf + Input.numberedRows(4))
        let reader = Probe.reader(emulator)
        #expect(emulator.scrollbackCount == 4)
        #expect(emulator.screen.firstLineNumber == 0)
        #expect(Probe.number(of: "2", in: reader) == 1)
        #expect(reader.line(1).map(Probe.text(of:)) == "2")
    }

    @Test func lineCapDropsAdvanceTheCounterByOneEach() {
        var emulator = Probe.emulator(columns: 8, rows: 3, lineCap: 5, Input.numberedRows(10))
        let number = Probe.number(of: "9", in: Probe.reader(emulator))
        #expect(number == 8)
        emulator.feed(Input.crlf + Input.text("x") + Input.crlf + Input.text("y"))
        // 12 lines written, 3 on the screen, 9 left the top, the cap keeps 5: 4 dropped.
        #expect(emulator.scrollbackCount == 5)
        #expect(emulator.screen.firstLineNumber == 4)
        let reader = Probe.reader(emulator)
        #expect(reader.lineRange == 4 ..< 12)
        #expect(Probe.number(of: "9", in: reader) == 8)
        let expected = (5 ... 10).map(String.init) + ["x", "y"]
        #expect(Probe.lines(reader) == expected)
    }

    @Test func everyLineHasItsWrittenNumberUnderTheCap() {
        let emulator = Probe.emulator(columns: 8, rows: 4, lineCap: 7, Input.numberedRows(50))
        let reader = Probe.reader(emulator)
        #expect(emulator.screen.firstLineNumber == 50 - 4 - 7)
        for number in reader.lineRange {
            #expect(reader.line(number).map(Probe.text(of:)) == String(number + 1))
        }
    }

    @Test func byteCapDropsAdvanceTheCounter() {
        let byteCap = 2000
        let emulator = Probe.emulator(columns: 40, rows: 2, byteCap: byteCap, Input.numberedRows(200))
        let reader = Probe.reader(emulator)
        #expect(emulator.scrollbackCount < 198)
        #expect(emulator.screen.firstLineNumber == 198 - emulator.scrollbackCount)
        for number in reader.lineRange {
            #expect(reader.line(number).map(Probe.text(of:)) == String(number + 1))
        }
    }

    @Test func zeroLineCapCountsEveryLineThatLeavesTheScreen() {
        let emulator = Probe.emulator(columns: 8, rows: 2, lineCap: 0, Input.numberedRows(6))
        #expect(emulator.scrollbackCount == 0)
        #expect(emulator.screen.firstLineNumber == 4)
        #expect(Probe.number(of: "5", in: Probe.reader(emulator)) == 4)
    }

    @Test func eraseScrollbackAdvancesByTheClearedCount() {
        var emulator = Probe.emulator(columns: 8, rows: 3, lineCap: 5, Input.numberedRows(10))
        #expect(emulator.screen.firstLineNumber == 2)
        #expect(emulator.scrollbackCount == 5)
        emulator.feed(Input.csi("3J"))
        #expect(emulator.scrollbackCount == 0)
        #expect(emulator.screen.firstLineNumber == 7)
        let reader = Probe.reader(emulator)
        #expect(reader.lineRange == 7 ..< 10)
        #expect(Probe.number(of: "8", in: reader) == 7)
    }

    @Test func fullResetAdvancesByTheClearedCount() {
        var emulator = Probe.emulator(columns: 8, rows: 3, Input.numberedRows(6))
        #expect(emulator.scrollbackCount == 3)
        emulator.feed(Input.esc("c"))
        #expect(emulator.scrollbackCount == 0)
        #expect(emulator.screen.firstLineNumber == 3)
    }

    @Test func softResetKeepsTheCounter() {
        var emulator = Probe.emulator(columns: 8, rows: 3, lineCap: 2, Input.numberedRows(8))
        #expect(emulator.screen.firstLineNumber == 3)
        emulator.feed(Input.csi("!p"))
        #expect(emulator.screen.firstLineNumber == 3)
    }

    @Test func reflowKeepsTheCounter() {
        var emulator = Probe.emulator(columns: 8, rows: 3, lineCap: 4, Input.numberedRows(10))
        #expect(emulator.screen.firstLineNumber == 3)
        emulator.resize(columns: 12, rows: 3)
        #expect(emulator.screen.firstLineNumber == 3)
        let reader = Probe.reader(emulator)
        #expect(reader.lineRange.lowerBound == 3)
        #expect(Probe.lines(reader).last == "10")
    }
}
