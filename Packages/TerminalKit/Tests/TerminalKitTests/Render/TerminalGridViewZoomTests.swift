import AppKit
@testable import TerminalKit
import Testing

/// Zoom / font change and frame changes recompute the grid (TE-REN-08).
@MainActor
struct TerminalGridViewZoomTests {
    private static let size = CGSize(width: 640, height: 400)
    private static let zoomedSize: Double = 26

    @Test func largerFontReportsFewerColumnsAndRowsAndResizesTheEngine() throws {
        let engine = TerminalEngine(columns: 10, rows: 3)
        let view = try RenderTestSupport.view(engine: engine, size: Self.size)
        let before = engine.gridSize
        var reported: [(Int, Int)] = []
        view.onGridSizeChange = { reported.append(($0, $1)) }
        let oldWidth = view.renderer.metrics.cellWidth
        view.apply(fontName: TerminalTestSupport.missingFontName, size: Self.zoomedSize)
        #expect(view.renderer.metrics.cellWidth > oldWidth)
        let last = try #require(reported.last)
        #expect(reported.count == 1)
        #expect(last.0 < before.columns)
        #expect(last.1 < before.rows)
        #expect(engine.gridSize == (last.0, last.1))
        #expect(view.lastInvalidatedRects == [view.bounds])
        #expect(last.0 == Int(Self.size.width / view.renderer.metrics.cellWidth))
    }

    @Test func frameChangeRecomputesTheGrid() throws {
        let engine = TerminalEngine(columns: 10, rows: 3)
        let view = try RenderTestSupport.view(engine: engine, size: Self.size)
        var reported: [(Int, Int)] = []
        view.onGridSizeChange = { reported.append(($0, $1)) }
        view.setFrameSize(CGSize(width: Self.size.width / 2, height: Self.size.height))
        view.setFrameSize(CGSize(width: Self.size.width / 2, height: Self.size.height))
        #expect(reported.count == 1)
        #expect(engine.gridSize.columns == reported.first?.0)
    }

    @Test func tinyFrameStillHasOneCell() throws {
        let engine = TerminalEngine(columns: 10, rows: 3)
        _ = try RenderTestSupport.view(engine: engine, size: CGSize(width: 1, height: 1))
        #expect(engine.gridSize == (TerminalRenderLayout.minimumColumns, TerminalRenderLayout.minimumRows))
    }
}
