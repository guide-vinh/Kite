import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// What a scroll draws again (brief T17 round B2): the frame carries only the dirty rows and the scroll count, the
/// view shifts its rows and its backing store, and draws only the exposed row, the changed rows, their neighbours,
/// the top row (its neighbour above scrolled away) and the cursor rows.
@MainActor
@Suite(.mainActorHeavy)
struct TerminalScrollShiftInvalidationTests {
    static let columns = 200
    static let rows = 60

    @Test func oneLineScrollAt200x60DrawsOnlyTheExposedRowItsNeighbourAndTheTopRow() throws {
        let host = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: 2)
        host.feed((0 ..< Self.rows).map { "line \($0)" }.joined(separator: "\r\n"))
        host.present()
        #expect(host.view.lastRedrawnRows == IndexSet(integersIn: 0 ..< Self.rows), "the first draw is full")
        host.feed("\r\nthe new line")
        host.present()
        let last = Self.rows - 1
        let exposed = 1, changed = 1, neighbours = 2 * TerminalRenderLayout.neighbourRows
        #expect(host.view.lastRedrawnRows.count <= exposed + changed + neighbours)
        #expect(host.view.lastRedrawnRows == IndexSet([0, last - 1, last]))
        #expect(host.view.rows[last].row.cells.first.map { host.view.rows[last].row.text(of: $0) } == "t")
        #expect(host.view.rows.map(\.index) == Array(0 ..< Self.rows), "the shifted rows are re-indexed")
        #expect(try host.canvas.differingPixelCount(from: host.fullRedraw()) == 0)
    }

    @Test func aScrollFrameCarriesTheDirtyRowsAndTheShift() {
        let engine = TerminalEngine(columns: 10, rows: 4)
        engine.feed(Array("a\r\nb\r\nc\r\nd".utf8))
        _ = engine.takeFrame()
        engine.feed(Array("\u{1B}7\u{1B}[1;1Hx\u{1B}8\r\ne".utf8))
        let frame = engine.takeFrame()
        #expect(frame.shiftedLines == 1)
        #expect(!frame.redrawsEverything)
        // Row 0 was rewritten, then scrolled away; the exposed row 3 is dirty.
        #expect(frame.renderRows.map(\.index) == [3])
    }

    @Test func aScrollOfTheWholeScreenRedrawsEverything() {
        let engine = TerminalEngine(columns: 10, rows: 3)
        _ = engine.takeFrame()
        engine.feed(Array("\u{1B}[3;1H\n\n\n".utf8))
        let frame = engine.takeFrame()
        #expect(frame.redrawsEverything)
        #expect(frame.shiftedLines == 0)
        #expect(frame.renderRows.map(\.index) == [0, 1, 2])
    }

    @Test func shiftedRowsMoveUpAndAreReindexed() {
        let rows = RenderTestSupport.renderRows("a\r\nb\r\nc", columns: 4, rows: 3)
        let shifted = TerminalGridView.rows(rows, shiftedUpBy: 1)
        #expect(shifted.map(\.index) == [0, 1, 2])
        #expect(shifted[0].row == rows[1].row)
        #expect(shifted[1].row == rows[2].row)
        #expect(TerminalGridView.rows(rows, shiftedUpBy: 3) == rows, "a shift of every row keeps nothing to move")
    }

    /// A context the store cannot copy into exactly (here a half-pixel offset) is drawn directly, as before.
    @Test func aContextOffTheDevicePixelGridIsDrawnDirectly() throws {
        let host = try ScrollShiftHost(columns: 10, rows: 3, scale: 2)
        host.feed("abc")
        #expect(host.view.backingFormat(for: host.canvas.context) != nil)
        host.canvas.context.saveGState()
        defer { host.canvas.context.restoreGState() }
        host.canvas.context.translateBy(x: 0.25, y: 0)
        #expect(host.view.backingFormat(for: host.canvas.context) == nil)
        #expect(!host.view.drawFromBackingStore(host.view.bounds, in: host.canvas.context))
    }

    @Test func leavingTheWindowDropsTheStore() throws {
        let host = try ScrollShiftHost(columns: 10, rows: 3, scale: 2)
        host.feed("abc")
        host.present()
        #expect(host.view.backing.store != nil)
        host.view.viewWillMove(toWindow: nil)
        #expect(host.view.backing.store == nil)
        #expect(try host.presentAndCompare() == 0)
        #expect(host.view.lastRedrawnRows == IndexSet(integersIn: 0 ..< 3), "a new store is drawn in full")
    }
}
