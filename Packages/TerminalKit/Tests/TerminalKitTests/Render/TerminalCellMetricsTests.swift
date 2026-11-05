import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// Cell metrics and exact glyph placement (TE-REN-01, ADR 0031 D6).
@MainActor
struct TerminalCellMetricsTests {
    private static let columns = 200

    private static func isIntegral(_ value: CGFloat) -> Bool {
        value == value.rounded()
    }

    @Test(arguments: RenderTestSupport.scales)
    func cellSizeIsWholeDevicePixels(scale: CGFloat) {
        let metrics = TerminalCellMetrics(font: RenderTestSupport.fonts().regular, scale: scale)
        #expect(metrics.cellWidth > 0)
        #expect(Self.isIntegral(metrics.cellWidth * scale))
        #expect(Self.isIntegral(metrics.cellHeight * scale))
        #expect(Self.isIntegral(metrics.baseline * scale))
        #expect(Self.isIntegral(metrics.underlineTop * scale))
        #expect(Self.isIntegral(metrics.lineThickness * scale))
        #expect(metrics.underlineTop + metrics.lineThickness <= metrics.cellHeight)
    }

    /// 200 `M`s: the ink of every cell has the same shape at the same offset in its cell — no drift — and the last
    /// glyph's ink starts in column 199.
    @Test(arguments: RenderTestSupport.scales)
    func twoHundredMsSitAtExactColumns(scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let rows = RenderTestSupport.renderRows(
            String(repeating: "M", count: Self.columns),
            columns: Self.columns,
            rows: 1
        )
        let canvas = try RenderTestSupport.draw(rows, columns: Self.columns, renderer: renderer)
        let background = renderer.colors.palette.background
        // Ink pixels of a cell as "dx,y" relative to the cell's left edge.
        func inkOffsets(column: Int) -> [String] {
            let rect = renderer.cellRect(row: 0, column: column)
            let originX = Int((rect.minX * scale).rounded())
            return canvas.inkPixels(in: rect, background: background).map { "\($0.x - originX),\($0.y)" }
        }
        func leftmostInk(column: Int) -> Int? {
            let rect = renderer.cellRect(row: 0, column: column)
            let originX = Int((rect.minX * scale).rounded())
            return canvas.inkPixels(in: rect, background: background).map { $0.x - originX }.min()
        }
        let first = inkOffsets(column: 1)
        #expect(!first.isEmpty)
        #expect(inkOffsets(column: Self.columns - 2) == first)
        // The last glyph's ink starts inside column 199, at the same offset as in column 1.
        let leftmost = try #require(leftmostInk(column: Self.columns - 1))
        #expect(leftmost >= 0)
        #expect(CGFloat(leftmost) < renderer.metrics.cellWidth * scale)
        #expect(leftmost == leftmostInk(column: 1))
    }
}
