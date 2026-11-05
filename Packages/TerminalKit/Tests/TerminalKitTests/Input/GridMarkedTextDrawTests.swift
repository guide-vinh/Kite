import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// TE-REN-10: marked text is drawn at the cursor with a single underline in the default foreground across the cells
/// it covers, and nothing of it is drawn without marked text. Probed in an offscreen render of the view's own rows.
@MainActor
struct GridMarkedTextDrawTests {
    @MainActor
    private struct Render {
        let canvas: OffscreenCanvas
        let renderer: TerminalGridRenderer
        let cell: CGRect

        /// The device pixels of the underline band (one line thickness at `underlineTop`) across `rect`.
        func underlineBand(_ rect: CGRect) -> [TerminalRGB] {
            let metrics = renderer.metrics
            let y = Int(((rect.minY + metrics.underlineTop + metrics.lineThickness / 2) * metrics.scale).rounded(.down))
            let minX = Int((rect.minX * metrics.scale).rounded()), maxX = Int((rect.maxX * metrics.scale).rounded())
            return (minX ..< maxX).map { canvas.pixel(x: $0, y: y) }
        }
    }

    private static func render(marked: String?) throws -> Render {
        let harness = try GridInputHarness()
        harness.feed("\u{1B}[2;3H")
        if let marked {
            harness.view.setMarkedText(
                marked, selectedRange: NSRange(location: marked.utf16.count, length: 0),
                replacementRange: GridInputHarness.noReplacement
            )
        }
        let renderer = harness.view.renderer
        let columns = harness.engine.gridSize.columns
        let size = CGSize(
            width: CGFloat(columns) * renderer.metrics.cellWidth,
            height: CGFloat(harness.view.rows.count) * renderer.metrics.cellHeight
        )
        let canvas = try OffscreenCanvas(size: size, scale: renderer.metrics.scale)
        renderer.draw(
            rows: harness.view.rows, in: canvas.context, clip: CGRect(origin: .zero, size: size), cursor: nil,
            markedText: harness.view.markedTextDrawState
        )
        return Render(canvas: canvas, renderer: renderer, cell: renderer.cellRect(row: 1, column: 2))
    }

    @Test func markedTextIsUnderlinedAcrossItsCellInTheForeground() throws {
        let render = try Self.render(marked: "â")
        let foreground = render.renderer.colors.palette.foreground
        let band = render.underlineBand(render.cell)
        #expect(!band.isEmpty)
        #expect(band.allSatisfy { $0 == foreground })
        let next = render.cell.offsetBy(dx: render.cell.width, dy: 0)
        #expect(render.underlineBand(next).allSatisfy { $0 == render.renderer.colors.palette.background })
        let glyph = render.canvas.inkPixels(in: render.cell, background: render.renderer.colors.palette.background)
        #expect(glyph.count > band.count, "the glyph is drawn as well as the underline")
    }

    @Test func withoutMarkedTextThereIsNoUnderline() throws {
        let render = try Self.render(marked: nil)
        let background = render.renderer.colors.palette.background
        #expect(render.underlineBand(render.cell).allSatisfy { $0 == background })
        #expect(render.canvas.isFilled(render.cell, with: background))
    }

    @Test func wideMarkedCharacterCoversTwoCells() throws {
        let render = try Self.render(marked: "漢")
        let wide = render.renderer.cellRect(row: 1, column: 2, span: 2)
        let foreground = render.renderer.colors.palette.foreground
        #expect(render.underlineBand(wide).allSatisfy { $0 == foreground })
        let after = render.renderer.cellRect(row: 1, column: 4)
        #expect(render.underlineBand(after).allSatisfy { $0 == render.renderer.colors.palette.background })
    }
}
