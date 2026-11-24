@testable import TerminalCore
import Testing

/// A scrollback length change while the screen runs (brief KE-C item 3, a Settings change): lowering it drops the
/// oldest lines now and moves `firstLineNumber` past them; raising it keeps every line and lets more in.
struct ScrollbackLengthChangeTests {
    private typealias Input = ScreenInput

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

    private static func texts(_ emulator: TerminalEmulator) -> [String] {
        (0 ..< emulator.scrollbackCount).map { text(of: emulator.scrollbackLine(at: $0)) }
    }

    @Test func lowerLengthDropsTheOldestLinesNow() {
        var emulator = TerminalEmulator(columns: 8, rows: 1, scrollbackLines: 3000)
        Self.pushNumbers(1 ... 2500, into: &emulator)
        let firstBefore = emulator.screen.firstLineNumber
        let screenLineBefore = emulator.screen.firstLineNumber + emulator.scrollbackCount
        _ = emulator.takeChanges()
        emulator.setScrollbackLines(1000)
        #expect(emulator.scrollbackCount == 1000)
        #expect(Self.texts(emulator) == (1501 ... 2500).map(String.init))
        #expect(emulator.screen.firstLineNumber == firstBefore + 1500)
        // The screen keeps its line numbers: only the dropped lines are gone.
        #expect(emulator.screen.firstLineNumber + emulator.scrollbackCount == screenLineBefore)
        #expect(emulator.takeChanges().needsFullRedraw)
    }

    @Test func lowerLengthKeepsItsCapForLaterOutput() {
        var emulator = TerminalEmulator(columns: 8, rows: 1, scrollbackLines: 3000)
        Self.pushNumbers(1 ... 2500, into: &emulator)
        emulator.setScrollbackLines(1000)
        Self.pushNumbers(2501 ... 2600, into: &emulator)
        #expect(emulator.scrollbackCount == 1000)
        #expect(Self.texts(emulator) == (1601 ... 2600).map(String.init))
    }

    @Test func higherLengthKeepsEverythingAndLetsMoreIn() {
        var emulator = TerminalEmulator(columns: 8, rows: 1, scrollbackLines: 1000)
        Self.pushNumbers(1 ... 1500, into: &emulator)
        let firstBefore = emulator.screen.firstLineNumber
        _ = emulator.takeChanges()
        emulator.setScrollbackLines(2000)
        #expect(Self.texts(emulator) == (501 ... 1500).map(String.init))
        #expect(emulator.screen.firstLineNumber == firstBefore)
        #expect(!emulator.takeChanges().needsFullRedraw)
        Self.pushNumbers(1501 ... 3000, into: &emulator)
        #expect(emulator.scrollbackCount == 2000)
        #expect(Self.texts(emulator) == (1001 ... 3000).map(String.init))
    }

    @Test func lengthIsClampedToTheSettingsRange() {
        var emulator = TerminalEmulator(columns: 8, rows: 1, scrollbackLines: 3000)
        Self.pushNumbers(1 ... 2500, into: &emulator)
        emulator.setScrollbackLines(1)
        #expect(emulator.screen.scrollbackLineCap == TerminalDefaults.minScrollbackLines)
        #expect(emulator.scrollbackCount == TerminalDefaults.minScrollbackLines)
        emulator.setScrollbackLines(Int.max)
        #expect(emulator.screen.scrollbackLineCap == TerminalDefaults.maxScrollbackLines)
    }

    @Test func ringStorageShrinksToTheKeptLines() {
        var scrollback = TerminalScrollback(lineCap: 100, byteCap: 1 << 20)
        for _ in 0 ..< 100 {
            scrollback.append(TerminalScrollbackLine())
        }
        #expect(scrollback.setLineCap(30) == 70)
        #expect(scrollback.count == 30)
        #expect(scrollback.setLineCap(60) == 0)
        for _ in 0 ..< 50 {
            scrollback.append(TerminalScrollbackLine())
        }
        #expect(scrollback.count == 60)
    }
}
