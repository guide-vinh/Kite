@testable import TerminalKit
import Testing

/// Step 50 X1b, plan §7.1: a Codex-style inline viewport on each engine. History inserted above the viewport with
/// `DECSTBM 1;n` reaches the scrollback in order, the viewport stays at the bottom, and the transcript overlay on the
/// alternate screen turns the wheel into arrow keys (DEC 1007) and leaves the history alone.
@MainActor
struct CodexStyleScreenTests {
    typealias Fixture = CodexStyleFixture

    private static let arrowUp = Array("\u{1B}[A".utf8)
    private static let arrowDown = Array("\u{1B}[B".utf8)

    private static func run(_ kind: AgentEngineKind) throws -> any AgentTestEngine {
        let engine = try AgentEngines.make(kind, columns: Fixture.columns, rows: Fixture.rows)
        engine.output(chunks: Fixture.chunks())
        return engine
    }

    /// The history rows above the viewport: the screen's rows down to the viewport, after the scrollback.
    private static func history(of engine: any AgentTestEngine) -> [String] {
        engine.scrollbackRows + engine.screenRows.prefix(Fixture.rows - Fixture.viewportHeight)
    }

    @Test(arguments: AgentEngineKind.allCases)
    func insertedHistoryReachesTheScrollbackInOrder(kind: AgentEngineKind) throws {
        let engine = try Self.run(kind)
        let inserted = Fixture.insertionCount * Fixture.linesPerInsertion
        try #require(inserted > Fixture.rows, "the run must fill the screen")
        #expect(Self.history(of: engine) == Fixture.expectedHistory(inserted: inserted))
        #expect(!engine.scrollbackRows.isEmpty)
    }

    @Test(arguments: AgentEngineKind.allCases)
    func viewportStaysAtTheBottomWithTheCursorInTheComposer(kind: AgentEngineKind) throws {
        let engine = try Self.run(kind)
        let viewport = Fixture.viewport(frame: Fixture.insertionCount).map(\.text)
        #expect(Array(engine.screenRows.suffix(Fixture.viewportHeight)) == viewport)
        let cursor = engine.cursor
        #expect(cursor.row == Fixture.rows - Fixture.viewportHeight + Fixture.composerRow)
        #expect(cursor.column == Fixture.composerColumn - 1)
    }

    @Test(arguments: AgentEngineKind.allCases)
    func overlayShowsOnTheAlternateScreenAndLeavesTheHistory(kind: AgentEngineKind) throws {
        let engine = try Self.run(kind)
        let before = Self.history(of: engine)
        engine.output(Fixture.openOverlay)
        #expect(engine.isAlternateScreen)
        #expect(engine.screenRows == Fixture.overlay.map(\.text))
        engine.output(Fixture.closeOverlay)
        #expect(!engine.isAlternateScreen)
        #expect(Self.history(of: engine) == before)
    }

    /// One wheel notch up, then one down, in the overlay (mouse reporting off): only arrow keys, and as many down as
    /// up. The count per notch is each engine's own (reported, not compared).
    @Test(arguments: AgentEngineKind.allCases)
    func wheelInTheOverlaySendsArrowKeys(kind: AgentEngineKind) throws {
        let engine = try Self.run(kind)
        engine.output(Fixture.openOverlay)
        _ = engine.takeSent()
        try AgentEngines.wheel(engine.view, lines: 1)
        let up = engine.takeSent()
        try AgentEngines.wheel(engine.view, lines: -1)
        let down = engine.takeSent()
        let count = up.count / Self.arrowUp.count
        #expect(count >= 1, "\(kind): \(up)")
        #expect(up == Array([[UInt8]](repeating: Self.arrowUp, count: count).joined()), "\(kind): \(up)")
        #expect(down == Array([[UInt8]](repeating: Self.arrowDown, count: count).joined()), "\(kind): \(down)")
        #expect(engine.screenRows == Fixture.overlay.map(\.text), "the wheel must not scroll the overlay")
    }
}
