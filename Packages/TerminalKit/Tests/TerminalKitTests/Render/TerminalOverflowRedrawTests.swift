import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Stacked Vietnamese diacritics overflow their row and are neither clipped nor left behind (TE-REN-04, ADR 0031
/// D6): redrawing only the rects the view invalidates, into a persistent bitmap, gives exactly a full redraw.
@MainActor
struct TerminalOverflowRedrawTests {
    /// A view over a new engine with the Vietnamese sample's grid, drawing at `scale` in `variant`.
    static func sampleView(
        variant: KiteSkyTheme.Variant, scale: CGFloat
    ) throws -> (TerminalGridView, TerminalEngine) {
        let engine = TerminalEngine(columns: VietnameseSample.columns, rows: VietnameseSample.rows)
        let view = try TerminalGridView(
            engine: engine,
            fontName: TerminalTestSupport.missingFontName,
            fontSize: RenderTestSupport.fontSize,
            theme: KiteSkyTheme.theme(variant),
            logger: TerminalTestSupport.logger,
            reduceMotion: { true },
            workspaceNotifications: NotificationCenter()
        )
        ScrollerStylePin.pin(view)
        view.renderer.apply(fonts: RenderTestSupport.fonts(), scale: scale)
        let metrics = view.renderer.metrics
        view.setFrameSize(CGSize(
            width: CGFloat(VietnameseSample.columns) * metrics.cellWidth,
            height: CGFloat(VietnameseSample.rows) * metrics.cellHeight
        ))
        return (view, engine)
    }

    static func fullRedraw(of view: TerminalGridView) throws -> OffscreenCanvas {
        let canvas = try OffscreenCanvas(size: view.bounds.size, scale: view.renderer.metrics.scale)
        view.renderer.draw(rows: view.rows, in: canvas.context, clip: view.bounds, cursor: view.cursorDrawState)
        return canvas
    }

    @Test(arguments: KiteSkyTheme.Variant.allCases, RenderTestSupport.scales)
    func incrementalRedrawEqualsFullRedraw(variant: KiteSkyTheme.Variant, scale: CGFloat) throws {
        let (view, engine) = try Self.sampleView(variant: variant, scale: scale)
        let persistent = try OffscreenCanvas(size: view.bounds.size, scale: scale)
        for (index, step) in VietnameseSample.steps.enumerated() {
            engine.feed(Array(step.utf8))
            view.renderNextFrame()
            let rects = view.lastInvalidatedRects
            if index > 0 {
                #expect(!rects.contains(view.bounds), "step \(index) redrew everything; the test needs partial redraws")
            }
            for rect in rects {
                view.renderer.draw(
                    rows: view.rows, in: persistent.context, clip: rect, cursor: view.cursorDrawState
                )
            }
            let full = try Self.fullRedraw(of: view)
            #expect(persistent.differingPixelCount(from: full) == 0, "step \(index), \(variant) @\(scale)x")
        }
    }

    /// Control: redrawing only the rewritten row, without its neighbours, leaves the old diacritics behind — so the
    /// test above would catch a renderer that stopped redrawing neighbour rows.
    @Test(arguments: RenderTestSupport.scales)
    func redrawingOnlyTheRewrittenRowLeavesStalePixels(scale: CGFloat) throws {
        let (view, engine) = try Self.sampleView(variant: .light, scale: scale)
        engine.feed(Array(VietnameseSample.steps[0].utf8))
        view.renderNextFrame()
        let persistent = try Self.fullRedraw(of: view)
        engine.feed(Array(VietnameseSample.steps[1].utf8))
        view.renderNextFrame()
        let rowOnly = view.renderer.rowRect(1, columns: VietnameseSample.columns)
        view.renderer.draw(rows: view.rows, in: persistent.context, clip: rowOnly, cursor: view.cursorDrawState)
        #expect(try persistent.differingPixelCount(from: Self.fullRedraw(of: view)) > 0)
    }

    /// The top of `Ẫ`'s stacked marks lies above its cell top: drawn into the row above, not clipped (NFC and NFD).
    @Test(arguments: ["\u{1EAA}", "A\u{0302}\u{0303}"], RenderTestSupport.scales)
    func stackedDiacriticsRiseAboveTheCellTop(text: String, scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let rows = RenderTestSupport.renderRows("\r\n\(text)", columns: 2, rows: 2)
        let canvas = try RenderTestSupport.draw(rows, columns: 2, renderer: renderer)
        let background = renderer.colors.palette.background
        let above = canvas.inkPixels(in: renderer.rowRect(0, columns: 2), background: background)
        #expect(!above.isEmpty, "no ink of the diacritics above row 1")
        // The ink above is the top of the marks, directly over the cell (not some other glyph).
        let cell = renderer.cellRect(row: 1, column: 0)
        #expect(above.allSatisfy { CGFloat($0.x) / scale < cell.maxX })
    }
}
