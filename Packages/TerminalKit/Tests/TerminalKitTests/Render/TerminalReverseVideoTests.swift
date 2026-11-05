import AppKit
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// DECSCNM (mode 5) in the renderer (T10 test 12): default foreground and background are drawn swapped while it is
/// set; explicit SGR colours stay; turning it on or off repaints everything.
@MainActor
struct TerminalReverseVideoTests {
    private static let size = CGSize(width: 300, height: 120)
    private static let columns = 10
    private static let fullBlock = "\u{2588}"

    /// The colour at the centre of cell (`column`, `row`) as the view's renderer draws its rows.
    private static func color(column: Int, row: Int, of view: TerminalGridView) throws -> TerminalRGB {
        let canvas = try RenderTestSupport.draw(view.rows, columns: columns, renderer: view.renderer)
        let metrics = view.renderer.metrics
        return canvas.pixel(atPoint: CGPoint(
            x: (CGFloat(column) + 0.5) * metrics.cellWidth, y: (CGFloat(row) + 0.5) * metrics.cellHeight
        ))
    }

    @Test func reverseVideoSwapsDefaultColoursAndKeepsSGRColours() throws {
        let theme = try KiteSkyTheme.theme(.light)
        let palette = TerminalRenderColors(theme: theme).palette
        let red = TerminalRenderColors.rgb(theme.ansi.red)
        let engine = TerminalEngine(columns: Self.columns, rows: 3)
        let view = try RenderTestSupport.view(engine: engine, size: Self.size)
        view.renderNextFrame()
        engine.feed(Array("\(Self.fullBlock)\u{1B}[31m\(Self.fullBlock)\u{1B}[0m".utf8))
        view.renderNextFrame()
        #expect(try Self.color(column: 0, row: 0, of: view) == palette.foreground)
        #expect(try Self.color(column: 5, row: 1, of: view) == palette.background)

        engine.feed(Array("\u{1B}[?5h".utf8))
        view.renderNextFrame()
        #expect(view.renderer.isReverseVideo)
        #expect(view.lastInvalidatedRects == [view.bounds])
        #expect(try Self.color(column: 0, row: 0, of: view) == palette.background)
        #expect(try Self.color(column: 1, row: 0, of: view) == red)
        #expect(try Self.color(column: 5, row: 1, of: view) == palette.foreground)

        engine.feed(Array("\u{1B}[?5l".utf8))
        view.renderNextFrame()
        #expect(!view.renderer.isReverseVideo)
        #expect(view.lastInvalidatedRects == [view.bounds])
        #expect(try Self.color(column: 0, row: 0, of: view) == palette.foreground)
        #expect(try Self.color(column: 1, row: 0, of: view) == red)
        #expect(try Self.color(column: 5, row: 1, of: view) == palette.background)
    }

    /// A theme change while DECSCNM is set keeps drawing reversed, in the new colours.
    @Test func themeChangeKeepsReverseVideo() throws {
        let engine = TerminalEngine(columns: Self.columns, rows: 3)
        let view = try RenderTestSupport.view(engine: engine, size: Self.size)
        engine.feed(Array("\u{1B}[?5h".utf8))
        view.renderNextFrame()
        let dark = try TerminalRenderColors(theme: KiteSkyTheme.theme(.dark))
        view.apply(colors: dark)
        #expect(view.renderer.palette.foreground == dark.palette.background)
        #expect(view.renderer.palette.background == dark.palette.foreground)
        #expect(view.renderer.palette.ansi == dark.palette.ansi)
        #expect(try Self.color(column: 5, row: 1, of: view) == dark.palette.foreground)
    }
}
