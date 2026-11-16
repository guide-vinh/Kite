@testable import TerminalKit
import Testing

/// Step 50 X1b, plan §7.1: a person who scrolled up to read keeps reading the same line while the spinner loop
/// repaints and the answer grows below (Kite: `TerminalViewport`; SwiftTerm: `userScrolling`). One wheel notch up
/// through the real `scrollWheel(with:)`.
@MainActor
struct AgentScrollPositionTests {
    typealias Fixture = ClaudeStyleFixture

    @Test(arguments: AgentEngineKind.allCases)
    func scrolledUpViewKeepsItsTopLineDuringTheSpinnerLoop(kind: AgentEngineKind) throws {
        let engine = try AgentEngines.make(kind)
        engine.output(chunks: Fixture.chunks())
        try #require(!engine.scrollbackRows.isEmpty)
        try AgentEngines.wheel(engine.view, lines: 1)
        let top = engine.topVisibleRow
        try #require(top != engine.screenRows.first, "the wheel did not scroll the view up")
        let scrollbackBefore = engine.scrollbackRows.count
        for frame in Fixture.frameCount ..< 2 * Fixture.frameCount {
            engine.output(Fixture.chunk(frame: frame))
            #expect(engine.topVisibleRow == top, "\(kind) frame \(frame)")
        }
        #expect(engine.scrollbackRows.count > scrollbackBefore, "the answer must have grown into the scrollback")
    }
}
