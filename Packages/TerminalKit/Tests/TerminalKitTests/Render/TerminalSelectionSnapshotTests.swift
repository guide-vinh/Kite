import AppKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// The T11 renders (brief T11 B test 9): a stream selection, a rectangular selection over a wide character, and a
/// scrolled-up viewport with a selection across scrollback and screen, in Kite Sky light and dark at 2×. Basic facts
/// are checked in every run; with `KITE_SNAPSHOT_DIR=<dir>` the PNGs are written there as
/// `t11-<sample>-<light|dark>@2x.png` for a person to look at (nothing is compared against stored images).
@MainActor
struct TerminalSelectionSnapshotTests {
    enum Sample: String, CaseIterable, Sendable {
        case selectionStream = "selection-stream"
        case selectionRect = "selection-rect"
        case scrolledViewport = "scrolled-viewport"
    }

    /// What one sample draws.
    struct Content {
        let rows: [TerminalRenderRow]
        let columns: Int
        let selection: TerminalSelectionDrawState
        let cursor: TerminalCursorDrawState?
        /// A selected cell and an unselected blank cell, as (row, column), for pixel probes.
        let selectedCell: (row: Int, column: Int)
        let unselectedCell: (row: Int, column: Int)
    }

    static let scale: CGFloat = 2
    static let columns = 32
    static let rows = 6
    static let text = "Kite selection test\r\nxin chào Việt Nam 漢字 ok\r\n\u{1B}[32m$\u{1B}[0m ls -la \u{1B}[1mbold\u{1B}[0m\r\n"

    private static func screenContent(rectangular: Bool) -> Content {
        let engine = TerminalEngine(columns: columns, rows: rows)
        engine.feed(Array(text.utf8))
        let reader = engine.reader()
        let first = reader.screenFirstLine
        let start = rectangular ? TerminalTextPosition(line: first, column: 3) : .init(line: first, column: 5)
        let end = rectangular ? TerminalTextPosition(line: first + 2, column: 19) : .init(line: first + 2, column: 4)
        var selection = TerminalSelection.begin(
            at: start,
            granularity: .character,
            rectangular: rectangular,
            in: reader
        )
        selection.extend(to: end, in: reader)
        return Content(
            rows: engine.takeFrame().renderRows,
            columns: columns,
            selection: TerminalSelectionDrawState(selection: selection, firstLine: first),
            cursor: nil,
            selectedCell: (1, 4),
            unselectedCell: (4, 10)
        )
    }

    private static func scrolledContent() throws -> Content {
        let engine = TerminalEngine(columns: columns, rows: rows)
        let view = try RenderTestSupport.view(engine: engine, size: CGSize(width: 260, height: 100))
        let lines = (0 ..< 20).map { "\u{1B}[3\($0 % 7 + 1)mline \($0)\u{1B}[0m history" }
        engine.feed(Array((lines.joined(separator: "\r\n") + "\r\n$ ").utf8))
        view.renderNextFrame()
        view.scrollViewport(by: 3)
        let reader = engine.reader()
        let top = view.viewport.topLine
        var selection = TerminalSelection.begin(
            at: TerminalTextPosition(line: top + 1, column: 2), granularity: .character, in: reader
        )
        selection.extend(to: TerminalTextPosition(line: top + 4, column: 6), in: reader)
        view.selection = selection
        let drawnSelection = try #require(view.selectionDrawState)
        return Content(
            rows: view.drawnRows,
            columns: engine.gridSize.columns,
            selection: drawnSelection,
            cursor: view.drawnCursor,
            selectedCell: (2, 4),
            unselectedCell: (0, 20)
        )
    }

    private static func content(_ sample: Sample) throws -> Content {
        switch sample {
        case .selectionStream: screenContent(rectangular: false)
        case .selectionRect: screenContent(rectangular: true)
        case .scrolledViewport: try scrolledContent()
        }
    }

    private static func render(_ content: Content, with renderer: TerminalGridRenderer) throws -> OffscreenCanvas {
        let size = CGSize(
            width: CGFloat(content.columns) * renderer.metrics.cellWidth,
            height: CGFloat(content.rows.count) * renderer.metrics.cellHeight
        )
        let canvas = try OffscreenCanvas(size: size, scale: renderer.metrics.scale)
        renderer.draw(
            rows: content.rows, in: canvas.context, clip: CGRect(origin: .zero, size: size), cursor: content.cursor,
            selection: content.selection
        )
        return canvas
    }

    /// The colour at the top-left corner of a cell (inside the cell, above any glyph ink).
    private static func corner(
        _ cell: (row: Int, column: Int), in canvas: OffscreenCanvas, renderer: TerminalGridRenderer
    ) -> TerminalRGB {
        let rect = renderer.cellRect(row: cell.row, column: cell.column)
        return canvas.pixel(atPoint: CGPoint(x: rect.minX + 0.5, y: rect.minY + 0.5))
    }

    @Test(arguments: Sample.allCases, KiteSkyTheme.Variant.allCases)
    func snapshot(sample: Sample, variant: KiteSkyTheme.Variant) throws {
        let renderer = try RenderTestSupport.renderer(scale: Self.scale, variant: variant)
        let content = try Self.content(sample)
        let canvas = try Self.render(content, with: renderer)
        let label = "\(sample.rawValue) \(variant)"
        let colors = renderer.colors
        #expect(colors.selection != colors.palette.background, "\(label)")
        #expect(Self.corner(content.selectedCell, in: canvas, renderer: renderer) == colors.selection, "\(label)")
        #expect(
            Self.corner(content.unselectedCell, in: canvas, renderer: renderer) == colors.palette.background,
            "\(label)"
        )
        // Glyphs are drawn over the selection in their own colours.
        let selectedRow = renderer.rowRect(content.selectedCell.row, columns: content.columns)
        #expect(!canvas.inkPixels(in: selectedRow, background: colors.selection).isEmpty, "\(label)")
        if sample == .scrolledViewport {
            #expect(content.cursor == nil, "\(label): the cursor row is below the view")
            #expect(GridMouseHarness.text(of: content.rows[0]).hasPrefix("line "), "\(label)")
        }
        if let directory = TerminalRenderSnapshotTests.snapshotDirectory {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let name = "t11-\(sample.rawValue)-\(variant.rawValue)@\(Int(Self.scale))x.png"
            try canvas.pngData().write(to: directory.appending(path: name))
        }
    }

    @Test func selectionColourIsTheThemeColourOverTheBackground() throws {
        for variant in KiteSkyTheme.Variant.allCases {
            let theme = try KiteSkyTheme.theme(variant)
            let colors = TerminalRenderColors(theme: theme)
            let expected = TerminalRenderColors.rgb(theme.background)
                .blended(toward: TerminalRenderColors.rgb(theme.selection), fraction: CGFloat(theme.selection.alpha))
            #expect(colors.selection == expected)
            #expect(theme.selection.alpha < 1)
        }
    }

    @Test func halfCoveredWideCharacterIsHighlightedWhole() {
        let content = Self.screenContent(rectangular: true)
        // Row 1 holds 漢 at columns 18–19; the rectangle ends at 19, inside it.
        let range = TerminalGridRenderer.selectedColumns(of: content.rows[1], in: content.selection)
        #expect(range == 3 ..< 20)
        #expect(TerminalGridRenderer.selectedColumns(of: content.rows[3], in: content.selection) == nil)
    }
}
