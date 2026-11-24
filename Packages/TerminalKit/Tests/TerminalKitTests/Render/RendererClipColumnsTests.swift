import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Brief KX-06: the renderer draws only the columns a clip rect crosses, plus `TerminalRenderLayout.clipMarginColumns`
/// on each side. Inside the clip the pixels are exactly those of a draw of the whole grid, for coloured backgrounds,
/// wide cells cut by the clip edge, decorations, italic and bold glyphs, and narrow clips such as the cursor overlay's.
@MainActor
struct RendererClipColumnsTests {
    private static let columns = 24
    private static let rows = 4
    private static let esc = "\u{1B}["
    /// Backgrounds, wide cells (CJK, emoji) at odd and even columns, underline styles, strike, overline, italic, bold.
    private static let text = [
        "\(esc)41m red \(esc)0m漢字\(esc)4mul\(esc)0m \(esc)9mstrike\(esc)0m \(esc)53mover\(esc)0m",
        "a漢b字c\(esc)3mitalic\(esc)0m \(esc)1mbold\(esc)0m 🙂x🙂",
        "\(esc)44;4:3m curly \(esc)0m\(esc)7m inv \(esc)0m\(esc)4:4mdotted\(esc)0m",
        "\(esc)42m                        \(esc)0m",
    ].joined(separator: "\r\n")

    @Test(arguments: RenderTestSupport.scales)
    func clippedDrawMatchesTheFullDrawInsideTheClip(scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let rows = RenderTestSupport.renderRows(Self.text, columns: Self.columns, rows: Self.rows)
        let full = try RenderTestSupport.draw(rows, columns: Self.columns, renderer: renderer)
        let width = renderer.metrics.cellWidth, height = renderer.metrics.cellHeight
        // Cell-aligned and unaligned clips: one column, a wide cell's tail only, the cursor overlay's three columns.
        let clips: [(column: CGFloat, span: CGFloat, row: Int, rowSpan: Int)] = [
            (0, 1, 0, 1), (5, 1, 0, 1), (6, 3, 0, 2), (2, 1, 1, 1), (10.5, 2.25, 1, 2), (20, 4, 1, 3),
            (7.25, 0.5, 2, 1), (23, 1, 3, 1), (0, 24, 0, 4),
        ]
        for clip in clips {
            // Whole points, so every device pixel at scale 1 and 2 lies wholly inside or outside the clip.
            let rect = CGRect(
                x: (clip.column * width).rounded(.down), y: (CGFloat(clip.row) * height).rounded(.down),
                width: (clip.span * width).rounded(.up), height: (CGFloat(clip.rowSpan) * height).rounded(.up)
            )
            let canvas = try OffscreenCanvas(
                size: CGSize(width: CGFloat(Self.columns) * width, height: CGFloat(Self.rows) * height), scale: scale
            )
            renderer.draw(rows: rows, in: canvas.context, clip: rect, cursor: nil)
            #expect(Self.differingPixels(canvas, full, in: rect, scale: scale) == 0, "clip \(clip) at \(scale)x")
        }
    }

    @Test func columnRangeCoversTheClipAndTheMargin() throws {
        let renderer = try RenderTestSupport.renderer(scale: 2)
        let width = renderer.metrics.cellWidth, margin = TerminalRenderLayout.clipMarginColumns
        let height = renderer.metrics.cellHeight
        #expect(renderer
            .columnRange(intersecting: CGRect(x: 0, y: 0, width: width, height: height)) == 0 ..< 1 + margin)
        let middle = CGRect(x: 10 * width + 1, y: 0, width: 2 * width, height: height)
        #expect(renderer.columnRange(intersecting: middle) == 10 - margin ..< 13 + margin)
        #expect(renderer.columnRange(intersecting: .zero).isEmpty)
    }

    private static func differingPixels(
        _ canvas: OffscreenCanvas, _ reference: OffscreenCanvas, in rect: CGRect, scale: CGFloat
    ) -> Int {
        let minX = Int(rect.minX * scale), maxX = min(Int(rect.maxX * scale), canvas.pixelWidth)
        let minY = Int(rect.minY * scale), maxY = min(Int(rect.maxY * scale), canvas.pixelHeight)
        var count = 0
        for y in minY ..< maxY {
            for x in minX ..< maxX where canvas.pixel(x: x, y: y) != reference.pixel(x: x, y: y) {
                count += 1
            }
        }
        return count
    }
}
