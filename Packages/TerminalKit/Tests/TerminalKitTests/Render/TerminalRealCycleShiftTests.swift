import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The scroll shift in AppKit's real display cycle (brief T17 round B5): a window that is never shown displays the
/// grid view (`displayIfNeeded()` + `CATransaction.flush()`); the view updates its layer from its backing store
/// (`updateLayer()`), never through `draw(_:)` and its display-list context, draws only the rows a scroll needs, and
/// the layer's pixels equal a full redraw in the window's colour space.
@MainActor
struct TerminalRealCycleShiftTests {
    static let columns = 14
    static let rows = 6

    static func fill(_ host: RealCycleHost) {
        host.feed((0 ..< rows).map(TerminalScrollShiftPixelTests.line).joined(separator: "\r\n"))
    }

    /// Runs the cycle and checks it went through `updateLayer()` (no `draw(_:)`, so no display-list context).
    static func cycleThroughTheLayer(_ host: RealCycleHost, _ comment: Comment? = nil) throws -> Int {
        host.view.backing.lastPath = nil
        let differing = try host.displayAndCompare()
        #expect(host.view.backing.lastPath == .layerContents, comment)
        return differing
    }

    @Test func oneLineScrollAt200x60DrawsOnlyTheExposedRowItsNeighbourAndTheTopRow() throws {
        let rows = 60
        let host = try RealCycleHost(columns: 200, rows: rows, scale: 2)
        defer { host.close() }
        host.feed((0 ..< rows).map { "line \($0)" }.joined(separator: "\r\n"))
        #expect(try Self.cycleThroughTheLayer(host) == 0)
        #expect(host.view.lastRedrawnRows == IndexSet(integersIn: 0 ..< rows), "the first update is full")
        host.feed("\r\nthe new line")
        #expect(host.view.lastInvalidatedRects == [host.view.bounds], "AppKit is told the whole view")
        #expect(try Self.cycleThroughTheLayer(host) == 0)
        let exposed = 1, changed = 1, neighbours = 2 * TerminalRenderLayout.neighbourRows
        #expect(host.view.lastRedrawnRows.count <= exposed + changed + neighbours)
        #expect(host.view.lastRedrawnRows == IndexSet([0, rows - 2, rows - 1]))
    }

    /// Stacked Vietnamese marks above and below (whose ink crosses the shifted row boundary), wide CJK and coloured
    /// backgrounds, eight single-line scrolls.
    @Test(arguments: RenderTestSupport.scales)
    func eachShiftedFrameEqualsAFullRedraw(scale: CGFloat) throws {
        let host = try RealCycleHost(columns: Self.columns, rows: Self.rows, scale: scale)
        defer { host.close() }
        Self.fill(host)
        #expect(try Self.cycleThroughTheLayer(host) == 0)
        for index in Self.rows ..< Self.rows + 8 {
            host.feed("\r\n" + TerminalScrollShiftPixelTests.line(index))
            #expect(try Self.cycleThroughTheLayer(host) == 0, "line \(index) @\(scale)x")
            #expect(host.view.lastRedrawnRows.count < Self.rows, "line \(index) was not a shift")
        }
    }

    /// An edit between scrolls (no shift) copies the shown surface and draws only the edited rows.
    @Test func anEditBetweenScrollsDrawsOnlyItsRows() throws {
        let host = try RealCycleHost(columns: Self.columns, rows: Self.rows, scale: 2)
        defer { host.close() }
        Self.fill(host)
        host.displayCycle()
        for index in Self.rows ..< Self.rows + 3 {
            host.feed("\r\n" + TerminalScrollShiftPixelTests.line(index))
            #expect(try Self.cycleThroughTheLayer(host) == 0)
            host.feed("\u{1B}7\u{1B}[2;3HỮ\u{1B}8")
            #expect(try Self.cycleThroughTheLayer(host) == 0, "line \(index)")
            #expect(host.view.lastRedrawnRows.count < Self.rows)
        }
    }

    /// A selection across the top rows survives a scroll and moves with them.
    @Test(arguments: RenderTestSupport.scales)
    func selectionCrossingTheShiftBoundary(scale: CGFloat) throws {
        let host = try RealCycleHost(columns: Self.columns, rows: Self.rows, scale: scale)
        defer { host.close() }
        Self.fill(host)
        let reader = host.engine.reader()
        let first = reader.screenFirstLine
        var selection = TerminalSelection.begin(
            at: TerminalTextPosition(line: first, column: 2), granularity: .character, rectangular: false, in: reader
        )
        selection.extend(to: TerminalTextPosition(line: first + 2, column: 5), in: reader)
        host.view.selection = selection
        host.view.invalidate([host.view.bounds])
        #expect(try Self.cycleThroughTheLayer(host) == 0)
        host.feed("\r\n" + TerminalScrollShiftPixelTests.line(20))
        #expect(host.view.selection != nil)
        #expect(try Self.cycleThroughTheLayer(host) == 0, "@\(scale)x")
        #expect(host.view.lastRedrawnRows.count < Self.rows)
    }

    /// DECSTBM: a region scroll draws only the region's rows and their neighbours.
    @Test(arguments: RenderTestSupport.scales)
    func scrollRegionRedrawsOnlyTheRegion(scale: CGFloat) throws {
        let host = try RealCycleHost(columns: Self.columns, rows: Self.rows, scale: scale)
        defer { host.close() }
        Self.fill(host)
        host.feed("\u{1B}[2;4r\u{1B}[4;1H") // rows 2–4 (indices 1–3), cursor on the region's bottom row
        host.displayCycle()
        host.feed("\r\n" + TerminalScrollShiftPixelTests.line(30) + "\r\n" + TerminalScrollShiftPixelTests.line(31))
        #expect(try Self.cycleThroughTheLayer(host) == 0, "@\(scale)x")
        let neighbours = TerminalRenderLayout.neighbourRows
        let drawn = host.view.lastRedrawnRows
        #expect(!drawn.isEmpty && drawn.allSatisfy { (1 - neighbours ... 3 + neighbours).contains($0) })
    }

    /// Three scrolls between two display cycles shift once by their sum.
    @Test func threeScrollsBetweenTwoCyclesShiftOnce() throws {
        let host = try RealCycleHost(columns: Self.columns, rows: Self.rows, scale: 2)
        defer { host.close() }
        Self.fill(host)
        host.displayCycle()
        for index in 40 ..< 43 {
            host.feed("\r\n" + TerminalScrollShiftPixelTests.line(index))
        }
        #expect(try Self.cycleThroughTheLayer(host) == 0)
        #expect(host.view.lastRedrawnRows.count < Self.rows)
    }
}
