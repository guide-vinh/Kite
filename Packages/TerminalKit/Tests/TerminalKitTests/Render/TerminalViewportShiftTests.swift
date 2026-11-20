import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Scrolling the scrollback viewport in AppKit's real display cycle (brief KX-07): a scroll of fewer lines than the
/// view's height moves the drawn pixels and draws only the rows it exposes (and their neighbours and the leading
/// edge), toward older lines and back, one step per cycle or several between two cycles; the layer always equals a
/// full redraw of what the view shows, and the rows kept from the last read equal a fresh read. Before KX-07 every
/// step drew every row.
@MainActor
struct TerminalViewportShiftTests {
    static let columns = 14
    static let rows = 6
    static let lines = 40

    /// Most rows a step of `lines` lines draws: the exposed rows, a neighbour row on each side and the leading edge.
    static func drawBound(_ lines: Int) -> Int {
        abs(lines) + 3 * TerminalRenderLayout.neighbourRows
    }

    /// `lines` lines of stacked Vietnamese marks, wide CJK and coloured backgrounds, scrolled up `offset` lines.
    static func host(scale: CGFloat, offset: Int = 10) throws -> RealCycleHost {
        let host = try RealCycleHost(columns: columns, rows: rows, scale: scale)
        host.feed((0 ..< lines).map(TerminalScrollShiftPixelTests.line).joined(separator: "\r\n"))
        host.view.scrollViewport(by: offset)
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        return host
    }

    /// The drawn rows' text, then the same after reading every row again: equal when the kept rows are right.
    static func expectKeptRowsMatchAFreshRead(_ host: RealCycleHost, _ comment: Comment) {
        let kept = host.view.drawnRows.map(GridMouseHarness.text(of:))
        host.view.reloadViewportRows()
        #expect(kept == host.view.drawnRows.map(GridMouseHarness.text(of:)), comment)
    }

    @Test(arguments: RenderTestSupport.scales)
    func eachStepEqualsAFullRedrawAndDrawsOnlyTheExposedRows(scale: CGFloat) throws {
        let host = try Self.host(scale: scale)
        defer { host.close() }
        for step in [1, 2, -1, 3, -2, -3, 1, -1] {
            host.view.scrollViewport(by: step)
            let comment: Comment = "step \(step) @\(scale)x"
            Self.expectKeptRowsMatchAFreshRead(host, comment)
            #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host, comment) == 0, comment)
            #expect(host.view.lastRedrawnRows.count <= Self.drawBound(step), comment)
            #expect(host.view.lastRedrawnRows.count < Self.rows, comment)
        }
    }

    /// A trackpad sends several events per display frame: their shifts add up, either way, into one update.
    @Test(arguments: [[1, 1, 1], [2, -1, 1], [-1, -1, -1], [3, -3, 1], [2, 1, -1]])
    func severalStepsBetweenTwoCyclesEqualAFullRedraw(steps: [Int]) throws {
        let host = try Self.host(scale: 2)
        defer { host.close() }
        for step in steps {
            host.view.scrollViewport(by: step)
        }
        Self.expectKeptRowsMatchAFreshRead(host, "steps \(steps)")
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0, "steps \(steps)")
        #expect(host.view.lastRedrawnRows.count < Self.rows, "steps \(steps)")
    }

    /// A burst of wheel events within one display frame: one snapshot and one update that draws only the exposed rows
    /// (before KX-07: a snapshot per event and every row drawn).
    @Test func aBurstOfWheelEventsReadsOnceAndDrawsOnlyTheExposedRows() throws {
        let host = try Self.host(scale: 2)
        defer { host.close() }
        let height = host.view.renderer.metrics.cellHeight
        let readsBefore = host.view.viewportScroll.reads
        let burst = [1, 1, -1, 1]
        for lines in burst {
            host.view.scrollWheel(
                TerminalWheelInput(deltaY: CGFloat(lines) * height, isPrecise: true), at: CGPoint(x: 1, y: 1)
            )
        }
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        #expect(host.view.viewportScroll.reads - readsBefore == 1)
        #expect(host.view.lastRedrawnRows.count <= Self.drawBound(burst.reduce(0, +)))
        #expect(host.view.lastRedrawnRows.count < Self.rows)
    }

    /// A selection moves with the shifted pixels.
    @Test func aSelectionMovesWithTheRows() throws {
        let host = try Self.host(scale: 2)
        defer { host.close() }
        let reader = host.engine.reader()
        let top = host.view.viewport.topLine
        var selection = TerminalSelection.begin(
            at: TerminalTextPosition(line: top + 1, column: 2), granularity: .character, rectangular: false, in: reader
        )
        selection.extend(to: TerminalTextPosition(line: top + 3, column: 5), in: reader)
        host.view.selection = selection
        host.view.invalidate([host.view.bounds])
        host.displayCycle()
        for step in [1, -2, 2] {
            host.view.scrollViewport(by: step)
            #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0, "step \(step)")
            #expect(host.view.lastRedrawnRows.count < Self.rows)
        }
    }

    /// Output the view has not taken yet changes the line numbers: the step reads every row and draws them all.
    @Test func outputSinceTheRowsWereReadRedrawsEverything() throws {
        let host = try Self.host(scale: 2)
        defer { host.close() }
        host.engine.feed(Array("\r\nnew output".utf8))
        host.view.scrollViewport(by: 1)
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        #expect(host.view.lastRedrawnRows.count == Self.rows)
        Self.expectKeptRowsMatchAFreshRead(host, "after output")
    }

    /// Output while the view shows only scrollback lines changes nothing in view: no row is read or drawn. Once the
    /// view shows screen rows, a frame redraws it.
    @Test func outputBelowAViewOfScrollbackLinesDrawsNothing() throws {
        let host = try Self.host(scale: 2, offset: Self.rows + 2)
        defer { host.close() }
        let readsBefore = host.view.viewportScroll.reads
        let shown = host.view.drawnRows.map(GridMouseHarness.text(of:))
        for index in 0 ..< 3 {
            host.feed("\r\nmore output \(index)")
            #expect(host.view.layerBacking.isClean, "frame \(index)")
            host.view.backing.lastPath = nil
            #expect(try host.displayAndCompare() == 0, "frame \(index)")
            #expect(host.view.backing.lastPath == nil, "frame \(index): AppKit had nothing to display")
        }
        #expect(host.view.viewportScroll.reads == readsBefore)
        #expect(host.view.drawnRows.map(GridMouseHarness.text(of:)) == shown)
        Self.expectKeptRowsMatchAFreshRead(host, "after output")
        host.view.scrollViewport(by: -(Self.rows + 3)) // now shows the bottom screen rows' neighbours
        host.displayCycle()
        host.feed("\r\nin view")
        #expect(!host.view.layerBacking.isClean)
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
    }

    /// Leaving or reaching the live screen and a jump of a whole view redraw everything, as before.
    @Test func theLiveEdgeAndLongJumpsRedrawEverything() throws {
        let host = try Self.host(scale: 2, offset: 2)
        defer { host.close() }
        for step in [Self.rows, -Self.rows - 2, 3] {
            host.view.scrollViewport(by: step)
            #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0, "step \(step)")
            #expect(host.view.lastRedrawnRows.count == Self.rows, "step \(step)")
        }
    }
}
