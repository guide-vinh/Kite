@testable import TerminalCore
import Testing

/// G7 (FR-TERM-103) on Kite's screen: where a turn's mark lands, that only a confirmed and closed turn counts, and the
/// edges: the scrollback trim, a reflowing resize, the alternate screen, a full repaint, Clear Terminal, RIS, and the
/// prompt records, which the turn bits must leave alone.
struct TerminalAgentTurnScreenTests {
    private static func emulator(columns: Int = 20, rows: Int = 6, lines: Int = 100) -> TerminalEmulator {
        TerminalEmulator(
            columns: columns, rows: rows, scrollbackLineCap: lines,
            maxScrollbackBytes: TerminalLimits.maxScrollbackBytes, maxStyles: TerminalLimits.maxStyles
        )
    }

    private static func feed(_ emulator: inout TerminalEmulator, _ text: String) {
        emulator.feed(Array(text.utf8))
    }

    /// The text of absolute `line`, as Copy gives it.
    private static func text(_ emulator: TerminalEmulator, line: Int) -> String? {
        TerminalCommandBlocks.outputText(line ..< line + 1, in: TerminalBufferReader(screen: emulator.screen))
    }

    private static func turnTexts(_ emulator: TerminalEmulator) -> [String] {
        emulator.screen.agentTurnLines().compactMap { text(emulator, line: $0) }
    }

    /// One turn: armed, `reply` printed, confirmed, closed.
    private static func turn(_ emulator: inout TerminalEmulator, reply: String) {
        emulator.armAgentTurn()
        feed(&emulator, reply)
        emulator.confirmAgentTurn()
        emulator.closeAgentTurn()
    }

    @Test func theTopmostRowPrintedInTheWindowTakesTheTurn() {
        var emulator = Self.emulator()
        Self.feed(&emulator, "one\r\ntwo\r\nthree\r\n> ask")
        emulator.armAgentTurn()
        // Ink-like: the cursor row first, then up two rows and the echo, then the live area below it.
        Self.feed(&emulator, "\r\u{1B}[K> \r\u{1B}[2A\u{1B}[K> ask echoed\r\n\u{1B}[Klive\r\n")
        emulator.confirmAgentTurn()
        emulator.closeAgentTurn()
        #expect(Self.turnTexts(emulator) == ["> ask echoed"])
        #expect(!emulator.screen.isAgentTurnArmed)
    }

    @Test func anUnconfirmedOrCancelledTurnLeavesNoMark() {
        var emulator = Self.emulator()
        emulator.armAgentTurn()
        Self.feed(&emulator, "vim says hi\r\n")
        emulator.closeAgentTurn()
        #expect(emulator.screen.agentTurnLines().isEmpty, "closed without confirmation")
        emulator.armAgentTurn()
        Self.feed(&emulator, "less says hi\r\n")
        emulator.cancelAgentTurn()
        Self.feed(&emulator, "later\r\n")
        #expect(emulator.screen.agentTurnLines().isEmpty)
    }

    @Test func aCandidateThatScrolledIntoTheScrollbackIsCommittedThere() {
        var emulator = Self.emulator(rows: 3)
        emulator.armAgentTurn()
        Self.feed(&emulator, "echo\r\n" + (1 ... 8).map { "answer \($0)\r\n" }.joined())
        #expect(emulator.screen.scrollbackCount > 0)
        emulator.confirmAgentTurn()
        emulator.closeAgentTurn()
        #expect(Self.turnTexts(emulator) == ["echo"])
        #expect(emulator.screen.scrollbackLine(at: 0).shellMarks.isAgentTurn)
    }

    @Test func turnsDropOutWithTheirLinesWhenTheScrollbackIsTrimmed() {
        var emulator = Self.emulator(rows: 3, lines: 4)
        Self.turn(&emulator, reply: "first\r\n")
        Self.feed(&emulator, "a\r\nb\r\n")
        Self.turn(&emulator, reply: "second\r\n")
        #expect(Self.turnTexts(emulator) == ["first", "second"])
        Self.feed(&emulator, (1 ... 3).map { "fill \($0)\r\n" }.joined())
        #expect(Self.turnTexts(emulator) == ["second"], "the first line left the scrollback, its turn with it")
        Self.feed(&emulator, (1 ... 6).map { "more \($0)\r\n" }.joined())
        #expect(emulator.screen.agentTurnLines().isEmpty)
    }

    @Test func aReflowingResizeKeepsTheTurnsOnTheirText() {
        var emulator = Self.emulator(columns: 20, rows: 4)
        Self.turn(&emulator, reply: "first turn answer is long\r\n")
        Self.feed(&emulator, "x\r\ny\r\nz\r\n")
        Self.turn(&emulator, reply: "second\r\n")
        #expect(Self.turnTexts(emulator) == ["first turn answer is", "second"], "the turn is the line's first row")
        emulator.resize(columns: 8, rows: 4)
        #expect(Self.turnTexts(emulator) == ["first tu", "second"])
        emulator.resize(columns: 30, rows: 5)
        #expect(Self.turnTexts(emulator) == ["first turn answer is long", "second"])
    }

    @Test func aResizeInTheWindowSettlesTheTurnFirst() {
        var emulator = Self.emulator(columns: 20, rows: 4)
        emulator.armAgentTurn()
        emulator.confirmAgentTurn()
        Self.feed(&emulator, "echo\r\n")
        emulator.resize(columns: 12, rows: 4)
        #expect(!emulator.screen.isAgentTurnArmed)
        Self.feed(&emulator, "\u{1B}[3;1H\u{1B}[Kredrawn\r\n")
        #expect(Self.turnTexts(emulator) == ["echo"], "the program's repaint after SIGWINCH moves nothing")
    }

    @Test func theAlternateScreenTakesNoTurn() {
        var emulator = Self.emulator()
        Self.feed(&emulator, "\u{1B}[?1049h")
        emulator.armAgentTurn()
        #expect(!emulator.screen.isAgentTurnArmed)
        Self.feed(&emulator, "overlay\r\n\u{1B}[?1049l")
        #expect(emulator.screen.agentTurnLines().isEmpty)
        emulator.armAgentTurn()
        emulator.confirmAgentTurn()
        Self.feed(&emulator, "main\r\n\u{1B}[?1049h\u{1B}[Hoverlay row\r\n")
        #expect(!emulator.screen.isAgentTurnArmed, "switching screens closed the turn")
        Self.feed(&emulator, "\u{1B}[?1049l")
        #expect(Self.turnTexts(emulator) == ["main"], "and the overlay's rows took nothing")
    }

    @Test func aFullRepaintClosesTheTurnBeforeItsFirstRow() {
        var emulator = Self.emulator()
        Self.feed(&emulator, "old\r\n")
        emulator.armAgentTurn()
        emulator.confirmAgentTurn()
        Self.feed(&emulator, "\u{1B}[2J\u{1B}[3J\u{1B}[Hrepainted\r\n")
        #expect(!emulator.screen.isAgentTurnArmed)
        #expect(emulator.screen.agentTurnLines().isEmpty, "the repaint's top row is no turn")
    }

    @Test func clearTerminalAndRISDropTheWindow() {
        var emulator = Self.emulator()
        Self.turn(&emulator, reply: "kept on screen\r\n")
        emulator.armAgentTurn()
        emulator.clearTerminal()
        #expect(!emulator.screen.isAgentTurnArmed)
        emulator.armAgentTurn()
        emulator.confirmAgentTurn()
        Self.feed(&emulator, "\u{1B}c")
        #expect(!emulator.screen.isAgentTurnArmed)
        Self.feed(&emulator, "after reset\r\n")
        #expect(emulator.screen.agentTurnLines().isEmpty)
    }

    @Test func turnsAreNoPrompts() {
        var emulator = Self.emulator()
        Self.turn(&emulator, reply: "answer\r\n")
        #expect(emulator.screen.shellPromptRecords().isEmpty)
        #expect(emulator.screen.agentTurnLines().count == 1)
    }

    @Test func anErasedCandidateIsGone() {
        var emulator = Self.emulator()
        emulator.armAgentTurn()
        emulator.confirmAgentTurn()
        Self.feed(&emulator, "\u{1B}[3;1Hcandidate\u{1B}[1;1H\u{1B}[0J")
        Self.feed(&emulator, "\u{1B}[5;1Hbelow")
        emulator.closeAgentTurn()
        #expect(emulator.screen.agentTurnLines().isEmpty, "ED cleared the row; later rows below are no turn")
    }
}
