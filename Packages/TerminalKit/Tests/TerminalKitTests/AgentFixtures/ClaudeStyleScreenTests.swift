@testable import TerminalKit
import Testing

/// Step 50 X1b, plan §7.1: what a Claude-style session leaves on the screen and in the scrollback, on each engine.
/// Expected text comes from the fixture's own model (`ClaudeStyleFixture.lines(after:)`), never from an engine.
@MainActor
struct ClaudeStyleScreenTests {
    typealias Fixture = ClaudeStyleFixture

    private static func padded(_ lines: [String]) -> [String] {
        lines + Array(repeating: "", count: max(0, Fixture.rows - lines.count))
    }

    /// The spinner loop with a growing answer: the screen shows the newest rows, the scrollback holds every older
    /// row once, in order, with no copy of an erased live area.
    @Test(arguments: AgentEngineKind.allCases)
    func spinnerLoopLeavesTheTranscriptInOrder(kind: AgentEngineKind) throws {
        let engine = try AgentEngines.make(kind)
        engine.output(chunks: Fixture.chunks())
        let all = Fixture.lines(after: Fixture.frameCount - 1).map(\.text)
        try #require(all.count > Fixture.rows, "the run must scroll")
        #expect(engine.screenRows == Array(all.suffix(Fixture.rows)))
        #expect(engine.scrollbackRows == Array(all.prefix(all.count - Fixture.rows)))
    }

    /// Ink repaints the whole live area on each keystroke: one input box, the newest text, nothing stacked.
    @Test(arguments: AgentEngineKind.allCases)
    func inputBoxRedrawnOnEachKeystrokeShowsOnce(kind: AgentEngineKind) throws {
        let engine = try AgentEngines.make(kind)
        engine.output(Fixture.chunk(frame: 0))
        let keystrokes = Fixture.typedPrompt.count
        for frame in 0 ..< keystrokes {
            engine.output(Fixture.keystroke(after: frame))
        }
        let expected = (Fixture.welcome + Fixture.transcript + Fixture.live(keystrokes)).map(\.text) + [""]
        #expect(engine.screenRows == Self.padded(expected))
        let written = engine.scrollbackRows.filter { !$0.isEmpty }
        #expect(written.isEmpty, "\(written.count) rows went to the scrollback")
    }

    /// `CSI 2 J` + `CSI 3 J` + home and a reprint: the scrollback is gone and the screen shows only the reprint.
    @Test(arguments: AgentEngineKind.allCases)
    func fullRedrawErasesTheScrollback(kind: AgentEngineKind) throws {
        let engine = try AgentEngines.make(kind)
        engine.output(chunks: Fixture.chunks())
        try #require(!engine.scrollbackRows.isEmpty)
        engine.output(Fixture.fullRedraw(after: Fixture.frameCount - 1))
        #expect(engine.scrollbackRows.isEmpty, "\(engine.scrollbackRows.count) rows left")
        #expect(engine.screenRows == Fixture.linesAfterFullRedraw(Fixture.frameCount - 1))
    }

    /// Truecolor, 256-colour, dim, italic, strikethrough and curly underline reach the cells they were written to.
    @Test(arguments: AgentEngineKind.allCases)
    func transcriptStylesReachTheirCells(kind: AgentEngineKind) throws {
        let engine = try AgentEngines.make(kind)
        engine.output(Fixture.chunk(frame: 0))
        let row = try #require(engine.screenRows.firstIndex(of: Fixture.styledLine.text))
        func style(of span: String) throws -> AgentCellStyle {
            try engine.style(row: row, column: #require(Fixture.styledLine.column(ofSpan: span)))
        }
        #expect(try style(of: Fixture.StyledSpan.removed).strikethrough)
        #expect(try style(of: Fixture.StyledSpan.added).foreground == .indexed(114))
        #expect(try style(of: Fixture.StyledSpan.note).italic)
        #expect(try style(of: Fixture.StyledSpan.typo).underline == AgentCellStyle.curlyUnderline)
        #expect(try style(of: Fixture.StyledSpan.hint).dim)
        let spinnerRow = try #require(engine.screenRows.firstIndex { $0.contains("Thinking") })
        #expect(engine.style(row: spinnerRow, column: 0).foreground == .rgb(red: 215, green: 119, blue: 87))
        #expect(engine.style(row: spinnerRow, column: 2) == AgentCellStyle())
    }
}
