@testable import TerminalCore
import Testing

/// OSC 133 marks on Kite's own screen (TE-SEQ-38 as changed in step 49, brief 49 Peer 1): they mark the cursor's
/// row, survive scrolling into the scrollback, reflow and the scrollback cap, and are read back as prompt records.
/// OSC 633 is queued for the host. (Before step 49 OSC 133 was "recognised and ignored".)
struct ShellRowMarkTests {
    private static func mark(_ body: String) -> [UInt8] {
        OSCInput.bel(body)
    }

    /// One prompt + command + output cycle as Kite's script sends it (133 then 633 for each mark).
    private static func cycle(_ command: String, output: [String], exit: Int) -> [UInt8] {
        var bytes = mark("133;A") + mark("633;A") + FixtureBytes.text("% " + command + "\r\n")
        bytes += mark("633;E;" + command + ";n") + mark("133;C") + mark("633;C")
        for line in output {
            bytes += FixtureBytes.text(line + "\r\n")
        }
        return bytes + mark("133;D;\(exit)") + mark("633;D;\(exit)")
    }

    private static func emulator(_ bytes: [UInt8], columns: Int = 20, rows: Int = 4, lines: Int = 100)
        -> TerminalEmulator
    {
        var emulator = TerminalEmulator(
            columns: columns, rows: rows, scrollbackLineCap: lines,
            maxScrollbackBytes: TerminalLimits.maxScrollbackBytes, maxStyles: TerminalLimits.maxStyles
        )
        emulator.feed(bytes)
        return emulator
    }

    @Test func semanticPromptMarksAreHandledNotIgnored() {
        var emulator = Self.emulator(Self.mark("133;A") + Self.mark("133;C") + Self.mark("133;D;2"))
        #expect(emulator.ignoredSequenceCount == 0)
        #expect(emulator.unhandledSequenceCount == 0)
        let marks = emulator.screen.row(at: 0).shellMarks
        #expect(marks.isPromptStart && marks.isCommandStart && marks.isCommandFinished)
        #expect(marks.exitStatus == 2)
        #expect(emulator.takeReplies().isEmpty)
    }

    @Test func malformedSemanticPromptIsIgnored() {
        let emulator = Self.emulator(Self.mark("133;D;x") + Self.mark("133;B"))
        #expect(emulator.ignoredSequenceCount == 2)
        #expect(emulator.screen.row(at: 0).shellMarks.isEmpty)
    }

    @Test func shellIntegrationPayloadsAreQueuedForTheHostInOrder() {
        var emulator = Self.emulator(Self.mark("633;A") + Self.mark("633;E;ls;n") + Self.mark("633;D;0"))
        #expect(emulator.ignoredSequenceCount == 0)
        let payloads = emulator.takeHostChanges().shellIntegrationPayloads
        #expect(payloads == [Array("A".utf8), Array("E;ls;n".utf8), Array("D;0".utf8)])
        #expect(emulator.takeHostChanges().shellIntegrationPayloads.isEmpty)
    }

    @Test func queuedPayloadsAreCapped() {
        let flood = (0 ..< TerminalLimits.maxPendingShellIntegrationPayloads + 5).flatMap { _ in Self.mark("633;A") }
        var emulator = Self.emulator(flood)
        #expect(emulator.takeHostChanges().shellIntegrationPayloads.count
            == TerminalLimits.maxPendingShellIntegrationPayloads)
    }

    @Test func promptRecordsFollowTheMarks() {
        let bytes = Self.cycle("true", output: [], exit: 0) + Self.cycle("false", output: ["x"], exit: 1)
            + Self.mark("133;A")
        let emulator = Self.emulator(bytes, rows: 10)
        let records = emulator.screen.shellPromptRecords()
        #expect(records == [
            TerminalPromptRecord(promptLine: 0, commandStartLine: 1, commandFinishedLine: 1, exitStatus: 0),
            TerminalPromptRecord(promptLine: 1, commandStartLine: 2, commandFinishedLine: 3, exitStatus: 1),
            TerminalPromptRecord(promptLine: 3),
        ])
    }

    @Test func marksScrollIntoTheScrollbackWithTheirRows() {
        let bytes = (0 ..< 4).flatMap { Self.cycle("c\($0)", output: ["out"], exit: $0) } + Self.mark("133;A")
        let emulator = Self.emulator(bytes, rows: 3)
        #expect(emulator.scrollbackCount > 0)
        let records = emulator.screen.shellPromptRecords()
        #expect(records.map(\.exitStatus) == [0, 1, 2, 3, nil])
        #expect(records.map(\.promptLine) == [0, 2, 4, 6, 8])
        #expect(emulator.scrollbackLine(at: 0).shellMarks.isPromptStart)
    }

    @Test func scrollbackCapDropsOnlyTheOldestPrompts() {
        let bytes = (0 ..< 6).flatMap { Self.cycle("c\($0)", output: ["out"], exit: $0) } + Self.mark("133;A")
        let emulator = Self.emulator(bytes, rows: 3, lines: 4)
        let records = emulator.screen.shellPromptRecords()
        #expect(emulator.screen.firstLineNumber > 0)
        #expect(records.last == TerminalPromptRecord(promptLine: 12))
        #expect(records.dropLast().allSatisfy { $0.exitStatus.map { $0 >= 3 } ?? false })
        #expect(records.map(\.promptLine) == records.map(\.promptLine).sorted())
    }

    @Test func reflowKeepsTheMarksOnTheLinesFirstRow() {
        let long = String(repeating: "w", count: 30)
        let bytes = Self.cycle(long, output: ["out"], exit: 7) + Self.cycle("ls", output: [], exit: 0)
            + Self.mark("133;A")
        var emulator = Self.emulator(bytes, columns: 40, rows: 10)
        let before = emulator.screen.shellPromptRecords()
        emulator.resize(columns: 10, rows: 10)
        let narrow = emulator.screen.shellPromptRecords()
        #expect(narrow.map(\.exitStatus) == before.map(\.exitStatus))
        #expect(narrow.count == 3)
        // The 32-column prompt line now takes 4 rows; its command's output starts after them.
        #expect(narrow[0].promptLine == 0 && narrow[0].commandStartLine == 4)
        emulator.resize(columns: 40, rows: 10)
        #expect(emulator.screen.shellPromptRecords() == before)
    }

    @Test func eraseDisplayClearsTheMarksEraseLineKeepsThem() {
        var emulator = Self.emulator(Self.mark("133;A") + FixtureBytes.text("% ") + FixtureBytes.text("\r\u{1B}[K"))
        #expect(emulator.screen.row(at: 0).shellMarks.isPromptStart)
        emulator.feed(FixtureBytes.text("\u{1B}[H\u{1B}[2J"))
        #expect(emulator.screen.row(at: 0).shellMarks.isEmpty)
        #expect(emulator.screen.shellPromptRecords().isEmpty)
    }

    @Test func theAlternateScreenGetsNoMarks() {
        let emulator = Self.emulator(FixtureBytes.text("\u{1B}[?1049h") + Self.mark("133;A"))
        #expect(emulator.screen.isAlternateScreenActive)
        #expect(emulator.screen.row(at: 0).shellMarks.isEmpty)
        #expect(emulator.ignoredSequenceCount == 1)
    }

    @Test func packedMarksKeepTheirExitStatus() {
        var marks = TerminalShellRowMarks()
        marks.markCommandFinished(exit: -5)
        #expect(marks.exitStatus == -5)
        marks.markCommandFinished(exit: nil)
        #expect(marks.exitStatus == nil && marks.isCommandFinished)
        marks.markCommandFinished(exit: Int32.max)
        #expect(marks.exitStatus == TerminalShellRowMarks.maxStoredExit)
        marks.markPromptStart()
        #expect(marks.isPromptStart && !marks.isCommandStart)
        #expect(MemoryLayout<TerminalScrollbackLine>.stride == 32)
    }
}
