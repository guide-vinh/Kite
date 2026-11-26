@testable import TerminalCore
import Testing

/// G7 (FR-TERM-103/104), the pure parts: whether a key takes an agent turn, where its candidate goes, which turn a
/// jump lands on, and the row-mark bits that carry a turn.
struct TerminalAgentTurnRuleTests {
    private static let carriageReturn: [UInt8] = [0x0D]
    private static let escapeReturn: [UInt8] = [0x1B, 0x0D]
    private static let lineFeed: [UInt8] = [0x0A]

    @Test func onlyCROrCRLFSubmits() {
        #expect(TerminalAgentTurnRule.isSubmit(Self.carriageReturn))
        #expect(TerminalAgentTurnRule.isSubmit([0x0D, 0x0A]), "↩ in line-feed/new-line mode")
        #expect(!TerminalAgentTurnRule.isSubmit(Self.escapeReturn), "⇧↩ and ⌥↩ as Meta: a new line in the prompt")
        #expect(!TerminalAgentTurnRule.isSubmit(Self.lineFeed), "⌃J: Codex's new line")
        #expect(!TerminalAgentTurnRule.isSubmit([]))
        #expect(!TerminalAgentTurnRule.isSubmit(Array("ls\r".utf8)), "a paste or typed text is never one key")
    }

    @Test func aTurnNeedsASubmitOnTheMainScreenWithAProgramInTheForeground() {
        let rule = TerminalAgentTurnRule.self
        #expect(rule.armsTurn(bytes: Self.carriageReturn, isAlternateScreen: false, foreground: .program))
        #expect(
            !rule.armsTurn(bytes: Self.carriageReturn, isAlternateScreen: false, foreground: .shell),
            "↩ at the shell's prompt is a command block, even one that starts an agent"
        )
        #expect(!rule.armsTurn(bytes: Self.carriageReturn, isAlternateScreen: false, foreground: .unknown))
        #expect(
            !rule.armsTurn(bytes: Self.carriageReturn, isAlternateScreen: true, foreground: .program),
            "the alternate screen has no scrollback"
        )
        #expect(!rule.armsTurn(bytes: Self.escapeReturn, isAlternateScreen: false, foreground: .program))
        #expect(!rule.armsTurn(bytes: Self.lineFeed, isAlternateScreen: false, foreground: .program))
        #expect(rule.keepsTurn(runsAIAgent: true))
        #expect(!rule.keepsTurn(runsAIAgent: false), "vim, less, a REPL: no turn")
    }

    @Test func theCandidateMovesOnlyUp() {
        #expect(TerminalAgentTurnRule.movesCandidate(printedRow: 9, candidateRow: nil))
        #expect(TerminalAgentTurnRule.movesCandidate(printedRow: 3, candidateRow: 5))
        #expect(!TerminalAgentTurnRule.movesCandidate(printedRow: 5, candidateRow: 5))
        #expect(!TerminalAgentTurnRule.movesCandidate(printedRow: 7, candidateRow: 5))
    }

    @Test func aJumpFromTheViewTakesTurnsOnScreen() {
        let lines = [10, 40, 52, 58]
        let view = TerminalAgentTurns.Origin.view(topLine: 50, rows: 10)
        #expect(TerminalAgentTurns.target(from: view, older: true, in: lines) == 58, "the latest one on screen")
        #expect(TerminalAgentTurns.target(from: view, older: false, in: lines) == 52, "below the top row")
        let above = TerminalAgentTurns.Origin.view(topLine: 60, rows: 10)
        #expect(TerminalAgentTurns.target(from: above, older: true, in: lines) == 58)
        #expect(TerminalAgentTurns.target(from: above, older: false, in: lines) == nil)
        #expect(TerminalAgentTurns.target(from: view, older: true, in: []) == nil)
    }

    @Test func aChainedJumpStepsFromTheLastTurn() {
        let lines = [10, 40, 52, 58]
        #expect(TerminalAgentTurns.target(from: .chained(turnLine: 58), older: true, in: lines) == 52)
        #expect(TerminalAgentTurns.target(from: .chained(turnLine: 52), older: false, in: lines) == 58)
        #expect(TerminalAgentTurns.target(from: .chained(turnLine: 10), older: true, in: lines) == nil)
        #expect(TerminalAgentTurns.target(from: .chained(turnLine: 58), older: false, in: lines) == nil)
    }

    @Test func theTurnBitsLiveBesideThePromptMarks() {
        var marks = TerminalShellRowMarks()
        marks.markCommandFinished(exit: 2)
        marks.markPendingAgentTurn()
        #expect(marks.isPendingAgentTurn && !marks.isAgentTurn)
        marks.commitPendingAgentTurn()
        #expect(marks.isAgentTurn && !marks.isPendingAgentTurn)
        #expect(marks.exitStatus == 2 && marks.isCommandFinished, "a turn keeps the row's other marks")
        var other = TerminalShellRowMarks()
        other.markPendingAgentTurn()
        other.clearPendingAgentTurn()
        #expect(other.isEmpty)
        var joined = TerminalShellRowMarks()
        joined.markPromptStart()
        #expect(joined.merged(with: marks).isAgentTurn, "a reflow join keeps the turn")
        #expect(marks.merged(with: joined).isAgentTurn)
    }
}
