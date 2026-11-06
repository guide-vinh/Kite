import SwiftTerm
import TerminalCore
import Testing

/// The replay comparison (brief T16 B2) on synthetic recordings and hand-made states.
@Suite("Claude replay comparison")
struct ClaudeReplayComparisonTests {
    private static func recording(_ events: [TermRecordingEvent]) -> TermRecording {
        TermRecording(
            program: "kite-session",
            version: "com.example.kite 1.0 (1)",
            size: TermRecordingSize(rows: 6, columns: 20),
            recordedDate: "2026-11-06",
            events: events,
            formatVersion: TermRecording.version2
        )
    }

    private static func output(_ text: String) -> TermRecordingEvent {
        .output(milliseconds: 0, bytes: Array(text.utf8))
    }

    @Test func plainStreamBothEmulatorsAgreeOnGivesAnEmptyReport() {
        let report = ClaudeReplayComparison.run(Self.recording([
            Self.output("hello\r\n\u{1B}[1;31mred\u{1B}[0m \u{1B}[4;38;2;1;2;3mu\u{1B}[m\r\n"),
            .input(milliseconds: 1, bytes: Array("ls\r".utf8)),
            .resize(milliseconds: 2, size: TermRecordingSize(rows: 8, columns: 30)),
            Self.output("\u{1B}[?2004h\u{1B}[?1h\u{1B}[3;5Hx\u{1B}[6n"),
        ]))
        #expect(report.checkpointCount == 2)
        #expect(report.isEmpty, "\(report.differences)")
        #expect(report.isSelfConsistent)
    }

    @Test func bothReadersSeeTextStylesCursorAndModes() {
        let bytes = Array("\u{1B}[?1049h\u{1B}[?25l\u{1B}[?2004h\u{1B}[?1002h\u{1B}[2;3H\u{1B}[1;7;38;5;9m日b".utf8)
        var emulator = TerminalEmulator(columns: 10, rows: 3, configuration: ScreenReplayRunner.configuration)
        emulator.feed(bytes)
        let delegate = ReplaySwiftTermDelegate()
        let terminal = SwiftTerm.Terminal(delegate: delegate, options: SwiftTerm.TerminalOptions(cols: 10, rows: 3))
        terminal.feed(byteArray: bytes)
        let expectedStyle = ReplayCellStyle(bold: true, inverse: true, foreground: .indexed(9))
        for state in [
            KiteReplayState.state(of: emulator),
            SwiftTermReplayState.state(of: terminal, delegate: delegate),
        ] {
            #expect(state.rows == ["", "  日b", ""])
            #expect(state.isAlternateScreen && !state.cursorVisible)
            #expect((state.cursorRow, state.cursorColumn) == (1, 5))
            #expect(state.styles[1][2] == expectedStyle && state.styles[1][4] == expectedStyle)
            #expect(state.styles[1][1] == .plain)
            #expect(state.modes[ReplayModes.bracketedPaste] == true && state
                .modes[ReplayModes.mouseButtonEvent] == true)
            #expect(state.modes[ReplayModes.mouseNormal] == false)
        }
    }

    @Test func diffListsTheDifferingRowsCellsCursorAndModes() {
        var ours = ReplayScreenState()
        ours.rows = ["same", "ours"]
        ours.styles = [[.plain, .plain], [.plain, ReplayCellStyle(bold: true)]]
        ours.modes = [ReplayModes.bracketedPaste: true, ReplayModes.applicationCursorKeys: false]
        var theirs = ours
        theirs.rows = ["same", "theirs", "extra"]
        theirs.styles = [[.plain, .plain], [ReplayCellStyle(foreground: .indexed(1)), .plain]]
        theirs.cursorColumn = 4
        theirs.cursorVisible = false
        theirs.isAlternateScreen = true
        theirs.modes[ReplayModes.bracketedPaste] = false
        let differences = ReplayStateDiff.differences(ours: ours, swiftTerm: theirs, checkpoint: 1)
        #expect(differences.map(\.location) == [
            "screen", "row 1", "row 2", "row 1 column 0", "row 1 column 1", "position", "visibility", "mode 2004",
        ])
        #expect(differences.allSatisfy { $0.checkpoint == 1 })
        #expect(differences[3].ours == "fg default bg default")
        #expect(differences[3].swiftTerm == "fg index 1 bg default")
        #expect(differences[4].ours == "bold fg default bg default")
        #expect(differences[2].ours.isEmpty && differences[2].swiftTerm == "extra")
        #expect(differences[5].swiftTerm == "row 0 column 4")
        #expect(differences[7].ours == "set" && differences[7].swiftTerm == "reset")
    }

    @Test func identicalStatesHaveNoDifferences() {
        var state = ReplayScreenState()
        state.rows = ["a"]
        state.styles = [[.plain]]
        #expect(ReplayStateDiff.differences(ours: state, swiftTerm: state, checkpoint: 0).isEmpty)
    }

    @Test func repliesAreAlignedInOrder() {
        let ours = Array("\u{1B}[0n\u{1B}[1;1R\u{1B}[?62c\u{1B}]11;x\u{07}".utf8)
        let theirs = Array("\u{1B}[I\u{1B}[0n\u{1B}[2;1R\u{1B}]11;x\u{07}".utf8)
        let differences = ReplayStateDiff.replyDifferences(ours: ours, swiftTerm: theirs, checkpoint: 0)
        #expect(differences.map(\.location) == ["our reply 2", "our reply 3", "SwiftTerm reply 1", "SwiftTerm reply 3"])
        #expect(differences[0].ours == "\\e[1;1R" && differences[0].swiftTerm == "(none)")
        #expect(differences[1].ours == "\\e[?62c")
        #expect(differences[2].swiftTerm == "\\e[I" && differences[3].swiftTerm == "\\e[2;1R")
        #expect(ReplayStateDiff.replyDifferences(ours: ours, swiftTerm: ours, checkpoint: 0).isEmpty)
    }

    @Test func alignmentFindsTheLongestCommonOrder() {
        let replies: [[UInt8]] = [[1], [2], [3], [4]]
        #expect(ReplyAlignment.unmatched(replies, [[2], [9], [4]]) == ([0, 2], [1]))
        #expect(ReplyAlignment.unmatched([], [[1]]) == ([], [0]))
        #expect(ReplyAlignment.unmatched(replies, replies) == ([], []))
    }

    @Test func reportListsAtMostTheCapPerCategoryAndCountsAll() {
        let extra = 5
        let differences = (0 ..< ReplayComparisonLimits.listedPerCategory + extra).map {
            ReplayDifference(category: .text, checkpoint: 0, location: "row \($0)", ours: "a", swiftTerm: "b")
        }
        let report = ReplayComparisonReport(checkpointCount: 1, differences: differences, isSelfConsistent: true)
        #expect(report.text.contains("+\(extra) more"))
        #expect(report.text.components(separatedBy: "\n").count(where: { $0.hasPrefix("    row ") })
            == ReplayComparisonLimits.listedPerCategory)
        #expect(report.summary == "checkpoints 1; screen 0, text 25, attributes 0, cursor 0, modes 0, replies 0; "
            + "self-consistent yes")
        #expect(report.text.contains("Modes not comparable (SwiftTerm does not expose them): 6 7 1004 1006"))
    }

    @Test func syntheticLiveRecordingIsSelfConsistentAndItsSummaryHasNoText() {
        let report = ClaudeReplayComparison.run(SyntheticLiveRecording.make())
        #expect(report.checkpointCount == 2)
        #expect(report.isSelfConsistent)
        #expect(!report.summary.contains("Welcome") && !report.summary.contains("bye"))
    }
}
