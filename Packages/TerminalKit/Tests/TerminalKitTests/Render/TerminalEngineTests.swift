import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// `TerminalEngine`: feeds from any thread, frames on main (ADR 0031 D6).
@MainActor
struct TerminalEngineTests {
    private nonisolated static let columns = 40
    private nonisolated static let rows = 12
    private nonisolated static let chunkCount = 300

    /// Mixed output: lines that scroll, colours, Vietnamese NFC, a wide character, cursor moves.
    private nonisolated static func chunk(_ index: Int) -> [UInt8] {
        let colour = index % 8
        var text = "\u{1B}[3\(colour)mline \(index) Tiếng Việt 中\u{1B}[0m\r\n"
        if index.isMultiple(of: 7) {
            text += "\u{1B}[\(index % rows + 1);5Hx\u{1B}[\(rows);1H"
        }
        return Array(text.utf8)
    }

    @Test func framesTakenOnMainWhileFeedingFromABackgroundTaskEndEqualToTheEmulator() async throws {
        let engine = TerminalEngine(columns: Self.columns, rows: Self.rows)
        let view = try RenderTestSupport.view(engine: engine, size: .zero)
        engine.resize(columns: Self.columns, rows: Self.rows)
        let fed = Counter()
        let feeder = Task.detached {
            for index in 0 ..< Self.chunkCount {
                engine.feed(Self.chunk(index))
                fed.increment()
            }
        }
        var framesTaken = 0
        while fed.value < Self.chunkCount {
            view.renderNextFrame()
            framesTaken += 1
            await Task.yield()
        }
        await feeder.value
        view.renderNextFrame()
        var reference = TerminalEmulator(columns: Self.columns, rows: Self.rows)
        for index in 0 ..< Self.chunkCount {
            reference.feed(Self.chunk(index))
        }
        #expect(view.rows.map(\.row) == (0 ..< Self.rows).map(reference.screen.row(at:)))
        #expect(Self.text(of: view.rows) == Self.text(of: reference.screen))
        #expect(Self.snapshotLines(of: view.rows) == Self.snapshotLines(of: reference.screen))
        #expect(view.cursor == reference.screen.cursor)
        #expect(framesTaken > 0)
    }

    @Test func frameAfterNoChangeIsEmpty() {
        let engine = TerminalEngine(columns: Self.columns, rows: Self.rows)
        let first = engine.takeFrame()
        #expect(first.changes.needsFullRedraw)
        #expect(first.renderRows.count == Self.rows)
        engine.feed(Array("hello".utf8))
        let second = engine.takeFrame()
        #expect(second.renderRows.map(\.index) == [0])
        #expect(second.cursorChanged)
        #expect(engine.takeFrame().isEmpty)
    }

    @Test func onChangeFiresOnlyWhenAFeedChangedSomething() {
        let engine = TerminalEngine(columns: Self.columns, rows: Self.rows)
        let calls = Counter()
        engine.setOnChange { calls.increment() }
        engine.feed(Array("a".utf8))
        engine.feed(Array("\u{1B}[0m".utf8))
        #expect(calls.value == 1)
    }

    @Test func dirtyRowsBeforeAScrollMoveUpWithIt() {
        var changes = TerminalScreenChanges(dirtyRows: [0, 3, 5])
        changes.merge(TerminalScreenChanges(dirtyRows: [9], scrolledUp: 2))
        #expect(changes.dirtyRows == [1, 3, 9])
        #expect(changes.scrolledUp == 2)
    }

    @Test func renderRowsCarryTheStylesTheirCellsUse() {
        let rows = RenderTestSupport.renderRows("\u{1B}[1;31mA\u{1B}[0mB", columns: 4, rows: 1)
        let row = rows[0]
        #expect(row.style(of: row.row.cells[0]) == TerminalStyle(foreground: .indexed(1), attributes: .bold))
        #expect(row.style(of: row.row.cells[1]) == .default)
    }

    private static func text(of rows: [TerminalRenderRow]) -> [String] {
        rows.map { renderRow in renderRow.row.cells.map { renderRow.row.text(of: $0) }.joined() }
    }

    /// The rows in `TerminalScreenSnapshot`'s row format (`|cells|`, a wide tail writes nothing, `  wrap`).
    private static func snapshotLines(of rows: [TerminalRenderRow]) -> [String] {
        rows.map { renderRow in
            let row = renderRow.row
            let cells = row.cells.filter { $0.width != .wideTail }.map { row.text(of: $0) }.joined()
            return "|\(cells)|" + (row.isSoftWrapped ? "  wrap" : "")
        }
    }

    /// The row lines of the reference screen's `TerminalScreenSnapshot` (the header line dropped).
    private static func snapshotLines(of screen: TerminalScreen) -> [String] {
        let lines = TerminalScreenSnapshot.text(of: screen).split(separator: "\n").map(String.init)
        return Array(lines.dropFirst().prefix(screen.rows))
    }

    private static func text(of screen: TerminalScreen) -> [String] {
        (0 ..< screen.rows).map { index in
            let row = screen.row(at: index)
            return row.cells.map { row.text(of: $0) }.joined()
        }
    }
}
