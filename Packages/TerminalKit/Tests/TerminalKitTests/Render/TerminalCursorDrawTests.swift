import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// Cursor shapes drawn at the cursor cell, probed in an offscreen render (TE-REN-09). The shape is set with DECSCUSR
/// (`CSI Ps SP q`) fed through the engine and read from its frame.
@MainActor
struct TerminalCursorDrawTests {
    private static let columns = 5
    private static let rows = 3
    private static let position = TerminalCursorPosition(row: 1, column: 2)

    private struct Render {
        let canvas: OffscreenCanvas
        let cell: CGRect
        let cursor: TerminalRGB
        let background: TerminalRGB
        let scale: CGFloat

        /// The device pixel `dx`, `dy` pixels in from the cell's top-left (negative: from the right/bottom).
        func pixel(dx: Int, dy: Int) -> TerminalRGB {
            let left = Int((cell.minX * scale).rounded()), right = Int((cell.maxX * scale).rounded())
            let top = Int((cell.minY * scale).rounded()), bottom = Int((cell.maxY * scale).rounded())
            return canvas.pixel(x: dx >= 0 ? left + dx : right + dx, y: dy >= 0 ? top + dy : bottom + dy)
        }
    }

    /// Renders after `CSI decscusr SP q`, the cursor moved to `position` and `text` written there.
    private static func render(
        decscusr: Int, hollow: Bool = false, text: String = "", scale: CGFloat
    ) throws -> Render {
        let renderer = try RenderTestSupport.renderer(scale: scale, variant: .dark)
        let engine = TerminalEngine(columns: columns, rows: Self.rows)
        engine.feed(Array("\u{1B}[\(decscusr) q\u{1B}[2;3H\(text)\u{1B}[2;3H".utf8))
        let frame = engine.takeFrame()
        let state = TerminalCursorDrawState(position: frame.cursor, shape: frame.cursorStyle.shape, isHollow: hollow)
        let canvas = try RenderTestSupport.draw(frame.renderRows, columns: columns, renderer: renderer, cursor: state)
        return Render(
            canvas: canvas,
            cell: renderer.cellRect(row: position.row, column: position.column),
            cursor: renderer.colors.cursor,
            background: renderer.colors.palette.background,
            scale: scale
        )
    }

    @Test(arguments: RenderTestSupport.scales)
    func blockFillsTheCellAndRedrawsTheGlyphInTheBackground(scale: CGFloat) throws {
        let render = try Self.render(decscusr: RenderTestSupport.steadyBlock, text: "M", scale: scale)
        #expect(render.pixel(dx: 0, dy: 0) == render.cursor)
        #expect(render.pixel(dx: -1, dy: -1) == render.cursor)
        let inCell = render.canvas.inkPixels(in: render.cell, background: render.cursor)
        let glyphPixels = inCell.filter { render.canvas.pixel(x: $0.x, y: $0.y) == render.background }
        #expect(!glyphPixels.isEmpty, "the glyph under the block is drawn in the background colour")
        let outside = render.cell.offsetBy(dx: render.cell.width, dy: 0)
        #expect(render.canvas.isFilled(outside, with: render.background))
    }

    @Test(arguments: RenderTestSupport.scales)
    func barIsAThinLineAtTheCellsLeft(scale: CGFloat) throws {
        let render = try Self.render(decscusr: RenderTestSupport.blinkingBar, scale: scale)
        #expect(render.pixel(dx: 0, dy: 0) == render.cursor)
        #expect(render.pixel(dx: 0, dy: -1) == render.cursor)
        #expect(render.pixel(dx: -1, dy: 0) == render.background)
    }

    @Test(arguments: RenderTestSupport.scales)
    func underlineIsAThinLineAtTheCellsBottom(scale: CGFloat) throws {
        let render = try Self.render(decscusr: RenderTestSupport.steadyUnderline, scale: scale)
        #expect(render.pixel(dx: 0, dy: -1) == render.cursor)
        #expect(render.pixel(dx: -1, dy: -1) == render.cursor)
        #expect(render.pixel(dx: 0, dy: 0) == render.background)
    }

    @Test(arguments: [RenderTestSupport.steadyBlock, RenderTestSupport.steadyUnderline, RenderTestSupport.blinkingBar])
    func hollowOutlinesTheCellForEveryShape(decscusr: Int) throws {
        let render = try Self.render(decscusr: decscusr, hollow: true, scale: 2)
        #expect(render.pixel(dx: 0, dy: 0) == render.cursor)
        #expect(render.pixel(dx: -1, dy: -1) == render.cursor)
        let centre = CGPoint(x: render.cell.midX, y: render.cell.midY)
        #expect(render.canvas.pixel(atPoint: centre) == render.background)
    }

    @Test func noCursorDrawsNothing() throws {
        let renderer = try RenderTestSupport.renderer(scale: 1)
        let rows = RenderTestSupport.renderRows("", columns: Self.columns, rows: Self.rows)
        let canvas = try RenderTestSupport.draw(rows, columns: Self.columns, renderer: renderer)
        let all = CGRect(x: 0, y: 0, width: 5 * renderer.metrics.cellWidth, height: 3 * renderer.metrics.cellHeight)
        #expect(canvas.isFilled(all, with: renderer.colors.palette.background))
    }
}
