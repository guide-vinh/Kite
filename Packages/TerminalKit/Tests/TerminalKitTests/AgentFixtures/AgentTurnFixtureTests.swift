import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// G7 (FR-TERM-103/104): agent turns over the byte shapes of both agents' fixtures on Kite's engine and view. A turn
/// is armed where the user's ↩ would be (the session does that after its foreground check), the agent's answer to the
/// submit is fed, the turn is confirmed and closed; the mark must sit on the echoed prompt, never in the agent's live
/// area or input box. Then Previous / Next Agent Turn move the real view and show the row cue, the focus untouched.
@MainActor
struct AgentTurnFixtureTests {
    typealias Claude = ClaudeStyleFixture
    typealias Codex = CodexStyleFixture

    private static func echo(_ prompt: String) -> AgentLine {
        AgentLine([.styled(AgentSequences.dim, "> "), .plain(prompt)])
    }

    private static func kite(rows: Int = Claude.rows) throws -> KiteAgentEngine {
        try #require(AgentEngines.make(.kite, rows: rows) as? KiteAgentEngine)
    }

    /// The text of absolute `line`.
    private static func text(_ engine: KiteAgentEngine, line: Int) -> String? {
        let reader = engine.engine.withState { TerminalBufferReader(screen: $0.emulator.screen) }
        return TerminalCommandBlocks.outputText(line ..< line + 1, in: reader).map(AgentEngines.trimmed)
    }

    private static func turnTexts(_ engine: KiteAgentEngine) -> [String] {
        engine.engine.agentTurnLines.compactMap { text(engine, line: $0) }
    }

    /// Ink's frame after a submit following frame `frame`: the live area erased, the prompt written into the
    /// transcript, the new live area under it.
    private static func claudeSubmit(_ prompt: String, after frame: Int) -> String {
        Claude.synchronized(
            AgentSequences.eraseLines(Claude.liveRowCount) + Claude.write([echo(prompt)] + Claude.live(frame + 1))
        )
    }

    /// One Claude-style turn: ↩ after frame `frame`, the submit frame, then `answers` answer frames.
    private static func claudeTurn(_ engine: KiteAgentEngine, prompt: String, after frame: Int, answers: Int) {
        engine.engine.armAgentTurn()
        engine.output(claudeSubmit(prompt, after: frame))
        engine.engine.confirmAgentTurn()
        for next in frame + 2 ..< frame + 2 + answers {
            engine.output(Claude.chunk(frame: next * Claude.answerEvery))
        }
        engine.engine.closeAgentTurn()
    }

    @Test func claudeTurnsMarkTheEchoedPromptNotTheLiveArea() throws {
        let engine = try Self.kite()
        engine.output(chunks: Claude.chunks(count: 6))
        Self.claudeTurn(engine, prompt: "first question", after: 5, answers: 30)
        Self.claudeTurn(engine, prompt: "second question", after: 40, answers: 30)
        #expect(Self.turnTexts(engine) == ["> first question", "> second question"])
        #expect(!engine.engine.agentTurnLines.isEmpty)
        let reader = engine.engine.withState { TerminalBufferReader(screen: $0.emulator.screen) }
        let first = try #require(engine.engine.agentTurnLines.first)
        #expect(
            first < reader.lineRange.lowerBound + engine.engine.withState { $0.emulator.screen.scrollbackCount },
            "the first turn scrolled into the scrollback with its row"
        )
    }

    @Test func aClaudeKeystrokeRepaintBeforeTheEchoDoesNotKeepTheMarkInTheInputBox() throws {
        let engine = try Self.kite()
        engine.output(chunks: Claude.chunks(count: 6))
        engine.engine.armAgentTurn()
        engine.output(Claude.keystroke(after: 5)) // A repaint of the live area alone comes first.
        engine.output(Self.claudeSubmit("asked late", after: 6))
        engine.engine.confirmAgentTurn()
        engine.engine.closeAgentTurn()
        #expect(Self.turnTexts(engine) == ["> asked late"])
    }

    /// The Codex-style session's next history insertion and viewport frame, `CodexStyleFixture.chunks` one step at a
    /// time.
    private static func codexStep(_ session: inout CodexStyleSession, _ lines: [AgentLine], frame: Int) -> String {
        session.insert(lines) + session.drawViewport(frame: frame)
    }

    @Test(arguments: [false, true])
    func codexTurnsMarkTheInsertedPromptNotTheComposer(composerFirst: Bool) throws {
        let engine = try Self.kite()
        var session = CodexStyleSession()
        engine.output(session.drawViewport(frame: 0))
        for insertion in 0 ..< 14 {
            let lines = (0 ..< Codex.linesPerInsertion).map { Codex.historyLine(insertion * 2 + $0) }
            engine.output(Self.codexStep(&session, lines, frame: insertion + 1))
        }
        engine.engine.armAgentTurn()
        if composerFirst {
            engine.output(session.drawViewport(frame: 15)) // The cleared composer is drawn before the history.
        }
        engine.output(Self.codexStep(&session, [Self.echo("add a test"), AgentLine(plain: "")], frame: 16))
        engine.engine.confirmAgentTurn()
        for insertion in 17 ..< 40 {
            engine.output(Self.codexStep(&session, [Codex.historyLine(insertion)], frame: insertion))
        }
        engine.engine.closeAgentTurn()
        #expect(Self.turnTexts(engine) == ["> add a test"])
    }

    @Test func codexsTranscriptOverlayTakesNoTurn() throws {
        let engine = try Self.kite()
        engine.output(chunks: Codex.chunks(insertions: 6))
        engine.output(Codex.openOverlay)
        #expect(!engine.engine.armAgentTurn(), "↩ in the overlay (alternate screen)")
        engine.output(Codex.closeOverlay)
        #expect(engine.engine.agentTurnLines.isEmpty)
    }

    @Test func previousAndNextMoveTheViewShowTheCueAndKeepTheFocus() throws {
        let engine = try Self.kite()
        engine.output(chunks: Claude.chunks(count: 6))
        for (index, prompt) in ["one", "two", "three"].enumerated() {
            Self.claudeTurn(engine, prompt: prompt, after: 5 + index * 40, answers: 30)
        }
        let view = engine.gridView
        let lines = engine.engine.agentTurnLines
        try #require(lines.count == 3)
        #expect(view.viewport.isAtBottom)
        #expect(view.jumpToAgentTurn(older: true))
        #expect(view.viewport.topLine == lines[2], "the latest turn is above the live screen: it becomes the top row")
        #expect(view.shownTurnCueLine == lines[2])
        #expect(view.turnCueFrame.minY == 0 && view.turnCueFrame.height == view.renderer.metrics.cellHeight)
        #expect(view.jumpToAgentTurn(older: true))
        #expect(view.viewport.topLine == lines[1])
        #expect(view.jumpToAgentTurn(older: true))
        #expect(view.viewport.topLine == lines[0])
        #expect(!view.jumpToAgentTurn(older: true), "no older turn")
        #expect(view.jumpToAgentTurn(older: false))
        #expect(view.viewport.topLine == lines[1])
        #expect(engine.window.firstResponder === view, "the terminal kept the keyboard focus")
        #expect(engine.takeSent().isEmpty, "nothing reached the program")
        view.scrollViewportToBottom()
        #expect(view.shownTurnCueLine == nil, "the cue leaves with its row")
    }
}
