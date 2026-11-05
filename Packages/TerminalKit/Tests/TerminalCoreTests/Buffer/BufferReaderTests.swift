@testable import TerminalCore
import Testing

/// `TerminalBufferReader` and `TerminalBufferLine` (brief T11 A2): absolute numbers over scrollback + screen, cells
/// read per column, soft wrap and wrap padding, the alternate screen.
struct BufferReaderTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    @Test func normalScreenCoversScrollbackThenScreen() {
        let emulator = Probe.emulator(columns: 6, rows: 2, Input.numberedRows(5))
        let reader = Probe.reader(emulator)
        #expect(reader.columns == 6)
        #expect(!reader.isAlternateScreen)
        #expect(reader.firstLineNumber == 0)
        #expect(reader.screenFirstLine == 3)
        #expect(reader.lineRange == 0 ..< 5)
        #expect(Probe.lines(reader) == ["1", "2", "3", "4", "5"])
        #expect(reader.line(-1) == nil)
        #expect(reader.line(5) == nil)
    }

    @Test func scrollbackLineReadsPastItsStoredCellsAsBlanks() throws {
        let emulator = Probe.emulator(columns: 6, rows: 1, Input.text("ab") + Input.crlf)
        let line = try #require(Probe.reader(emulator).line(0))
        #expect(line.columns == 6)
        #expect(line.characters(at: 1) == ["b"])
        #expect(line.characters(at: 2) == [" "])
        #expect(line.characters(at: 5) == [" "])
        #expect(line.width(at: 5) == .narrow)
        #expect(line.characters(at: 6) == [" "])
        #expect(line.characters(at: -1) == [" "])
    }

    @Test func wideCharactersAndClustersReadWhole() throws {
        let bytes = Input.text("中e\u{301}x") + Input.crlf + Input.text("中e\u{301}x")
        let emulator = Probe.emulator(columns: 6, rows: 1, bytes)
        let reader = Probe.reader(emulator)
        for number in 0 ... 1 {
            let line = try #require(reader.line(number))
            #expect(line.width(at: 0) == .wideHead)
            #expect(line.width(at: 1) == .wideTail)
            #expect(line.characters(at: 0) == ["中"])
            #expect(line.characters(at: 1) == [" "])
            #expect(line.characters(at: 2) == ["e", "\u{301}"])
            #expect(line.headColumn(of: 1) == 0)
            #expect(line.endColumn(of: 1) == 2)
            #expect(line.endColumn(of: 2) == 3)
            #expect(Probe.text(of: line) == "中e\u{301}x")
        }
    }

    @Test func softWrapAndWrapPaddingOnScreenAndInScrollback() throws {
        // "abc" fills 3 of 4 columns; the wide character does not fit in the last one and wraps.
        var emulator = Probe.emulator(columns: 4, rows: 2, Input.text("abc中"))
        var line = try #require(Probe.reader(emulator).line(0))
        #expect(line.isSoftWrapped)
        #expect(line.endsWithWrapPadding)
        #expect(line.textEnd == 3)
        emulator.feed(Input.crlf + Input.crlf)
        let reader = Probe.reader(emulator)
        #expect(reader.screenFirstLine == 2)
        line = try #require(reader.line(0))
        #expect(line.isSoftWrapped)
        #expect(line.endsWithWrapPadding)
        #expect(line.textEnd == 3)
        let next = try #require(reader.line(1))
        #expect(!next.isSoftWrapped)
        #expect(next.textEnd == 4)
        #expect(next.characters(at: 0) == ["中"])
    }

    @Test func alternateScreenCoversOnlyTheScreenRows() {
        var emulator = Probe.emulator(columns: 6, rows: 2, Input.numberedRows(5))
        emulator.feed(Input.csi("?1049h") + Input.csi("H") + Input.text("alt"))
        let reader = Probe.reader(emulator)
        #expect(reader.isAlternateScreen)
        #expect(reader.lineRange == 3 ..< 5)
        #expect(reader.line(2) == nil)
        #expect(Probe.lines(reader) == ["alt", ""])
    }

    @Test func readerKeepsTheScreenItWasBuiltFrom() {
        var emulator = Probe.emulator(columns: 6, rows: 2, Input.text("old"))
        let reader = Probe.reader(emulator)
        emulator.feed(Input.cr + Input.text("new") + Input.crlf + Input.crlf)
        #expect(Probe.lines(reader) == ["old", ""])
        #expect(Probe.lines(Probe.reader(emulator)) == ["new", "", ""])
    }
}
