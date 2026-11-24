@testable import TerminalCore
import Testing

/// Command blocks on Kite's own screen (brief 49 Peer 4, FR-TERM-23/24/27), fed streams with marks as Kite's zsh script
/// writes them (as in `ShellRowMarkTests`): the last command's output text and selection, the failed prompts through a
/// reflowing resize and a scrollback trim, and Clear Terminal. Nothing here produces a reply for the PTY.
struct TerminalCommandBlocksScreenTests {
    private static func mark(_ body: String) -> [UInt8] {
        OSCInput.bel(body)
    }

    /// One prompt + command + output cycle (133 then 633 for each mark).
    private static func cycle(_ command: String, output: [String], exit: Int) -> [UInt8] {
        var bytes = mark("133;A") + mark("633;A") + FixtureBytes.text("% " + command + "\r\n")
        bytes += mark("633;E;" + command + ";n") + mark("133;C") + mark("633;C")
        for line in output {
            bytes += FixtureBytes.text(line + "\r\n")
        }
        return bytes + mark("133;D;\(exit)") + mark("633;D;\(exit)")
    }

    private static let idlePrompt = mark("133;A") + mark("633;A") + FixtureBytes.text("% ")

    private static func emulator(_ bytes: [UInt8], columns: Int = 20, rows: Int = 6, lines: Int = 100)
        -> TerminalEmulator
    {
        var emulator = TerminalEmulator(
            columns: columns, rows: rows, scrollbackLineCap: lines,
            maxScrollbackBytes: TerminalLimits.maxScrollbackBytes, maxStyles: TerminalLimits.maxStyles
        )
        emulator.feed(bytes)
        return emulator
    }

    private static func lastOutput(_ emulator: TerminalEmulator) -> String? {
        let screen = emulator.screen
        guard let lines = TerminalCommandBlocks.lastOutputLines(in: screen.shellPromptRecords()) else {
            return nil
        }
        return TerminalCommandBlocks.outputText(lines, in: TerminalBufferReader(screen: screen))
    }

    /// The characters of grid row `row`, trailing spaces trimmed.
    private static func text(of screen: TerminalScreen, row: Int) -> String {
        var text = ""
        for column in 0 ..< screen.columns where screen.row(at: row).cells[column].width != .wideTail {
            text.unicodeScalars.append(contentsOf: screen.characters(atRow: row, column: column))
        }
        while text.last == " " {
            text.removeLast()
        }
        return text
    }

    @Test func multiLineOutputIsExactWithTrailingBlankLinesDropped() {
        let bytes = Self.cycle("ls", output: ["alpha", "  beta  ", "", "gamma", "", ""], exit: 0) + Self.idlePrompt
        let emulator = Self.emulator(bytes, rows: 12)
        #expect(Self.lastOutput(emulator) == "alpha\n  beta\n\ngamma")
    }

    @Test func wrappedRowsAreJoined() {
        let long = String(repeating: "abcde", count: 9) // 45 characters on 20 columns: three rows
        let emulator = Self.emulator(Self.cycle("cat", output: [long, "end"], exit: 0) + Self.idlePrompt, rows: 12)
        #expect(Self.lastOutput(emulator) == long + "\nend")
    }

    @Test func aCommandThatPrintedNothingHasEmptyOutput() {
        let emulator = Self.emulator(Self.cycle("true", output: [], exit: 0) + Self.idlePrompt)
        #expect(Self.lastOutput(emulator) == "")
    }

    @Test func aRunningCommandLeavesThePreviousOutputLast() {
        let running = Self.idlePrompt + FixtureBytes.text("sleep 9\r\n") + Self.mark("133;C")
            + FixtureBytes.text("zz\r\n")
        let emulator = Self.emulator(Self.cycle("echo hi", output: ["hi"], exit: 0) + running, rows: 12)
        #expect(Self.lastOutput(emulator) == "hi")
    }

    @Test func noMarksNoOutput() {
        #expect(Self.lastOutput(Self.emulator(FixtureBytes.text("plain\r\n% "))) == nil)
    }

    @Test func theSelectionCoversTheOutputRowsUpToTheLastText() throws {
        let bytes = Self.cycle("ls", output: ["one", "two", ""], exit: 0) + Self.idlePrompt
        let screen = Self.emulator(bytes, rows: 12).screen
        let reader = TerminalBufferReader(screen: screen)
        let lines = try #require(TerminalCommandBlocks.lastOutputLines(in: screen.shellPromptRecords()))
        #expect(lines == 1 ..< 4)
        let selection = try #require(TerminalCommandBlocks.outputSelection(lines, in: reader))
        #expect(selection.start == TerminalTextPosition(line: 1, column: 0))
        #expect(selection.end == TerminalTextPosition(line: 2, column: 20))
        #expect(TerminalSelectionText.text(of: selection, in: reader) == "one\ntwo")
        #expect(TerminalCommandBlocks.outputSelection(4 ..< 4, in: reader) == nil)
    }

    @Test func failedPromptsAreTheNonZeroExitsAndSurviveReflow() {
        let bytes = Self.cycle("false", output: ["x"], exit: 1) + Self.cycle("sleep 9", output: ["^C"], exit: 130)
            + Self.cycle(String(repeating: "w", count: 30), output: ["ok"], exit: 0) + Self.idlePrompt
        var emulator = Self.emulator(bytes, columns: 40, rows: 12)
        let failed = TerminalCommandBlocks.failedPrompts(in: emulator.screen.shellPromptRecords())
        #expect(failed == [
            TerminalFailedPrompt(line: 0, exitStatus: 1), TerminalFailedPrompt(line: 2, exitStatus: 130),
        ])
        emulator.resize(columns: 10, rows: 12)
        let narrow = TerminalCommandBlocks.failedPrompts(in: emulator.screen.shellPromptRecords())
        #expect(narrow.map(\.exitStatus) == [1, 130])
        #expect(Self.lastOutput(emulator) == "ok")
    }

    @Test func trimmedPromptsLoseTheirFailureMarks() {
        let bytes = (0 ..< 8).flatMap { Self.cycle("c\($0)", output: ["out"], exit: $0 % 2) } + Self.idlePrompt
        let emulator = Self.emulator(bytes, rows: 3, lines: 4)
        let screen = emulator.screen
        let failed = TerminalCommandBlocks.failedPrompts(in: screen.shellPromptRecords())
        #expect(!failed.isEmpty)
        #expect(failed.allSatisfy { $0.line >= screen.firstLineNumber })
        #expect(failed.count < 4) // 4 of the 8 commands failed; the oldest left with the trimmed lines
        #expect(Self.lastOutput(emulator) == "out")
    }

    @Test func clearKeepsThePromptLineAtTheTopAndDropsTheMarksAbove() {
        let bytes = (0 ..< 5).flatMap { Self.cycle("c\($0)", output: ["out"], exit: 1) } + Self.idlePrompt
        var emulator = Self.emulator(bytes, rows: 4)
        #expect(emulator.scrollbackCount > 0)
        let promptLine = emulator.screen.shellPromptRecords().last?.promptLine
        emulator.clearTerminal()
        let screen = emulator.screen
        #expect(screen.scrollbackCount == 0)
        #expect(screen.cursor == TerminalCursorPosition(row: 0, column: 2))
        #expect(Self.text(of: screen, row: 0) == "%")
        #expect((1 ..< screen.rows).allSatisfy { Self.text(of: screen, row: $0).isEmpty })
        let records = screen.shellPromptRecords()
        #expect(records.map(\.promptLine) == [promptLine].compactMap(\.self)) // the kept prompt keeps its number
        #expect(TerminalCommandBlocks.failedPrompts(in: records).isEmpty)
        #expect(Self.lastOutput(emulator) == nil)
        #expect(emulator.takeReplies().isEmpty)
    }

    @Test func clearWhileACommandRunsKeepsTheCursorLine() {
        let bytes = Self.cycle("c0", output: ["out"], exit: 0) + Self.idlePrompt + FixtureBytes.text("top\r\n")
            + Self.mark("133;C") + FixtureBytes.text("line 1\r\nline 2")
        var emulator = Self.emulator(bytes, rows: 8)
        emulator.clearTerminal()
        let screen = emulator.screen
        #expect(screen.cursor.row == 0)
        #expect(Self.text(of: screen, row: 0) == "line 2")
        #expect(screen.scrollbackCount == 0)
    }

    @Test func clearOnTheAlternateScreenOnlyDropsTheScrollback() {
        let bytes = (0 ..< 5).flatMap { Self.cycle("c\($0)", output: ["out"], exit: 0) }
            + FixtureBytes.text("\u{1B}[?1049h\u{1B}[Hfull screen") // 1049 keeps the cursor row; programs home it.
        var emulator = Self.emulator(bytes, rows: 4)
        emulator.clearTerminal()
        #expect(emulator.screen.isAlternateScreenActive)
        #expect(emulator.scrollbackCount == 0)
        #expect(Self.text(of: emulator.screen, row: 0) == "full screen")
    }
}
