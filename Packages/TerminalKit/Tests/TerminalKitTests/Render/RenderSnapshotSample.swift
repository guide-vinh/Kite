import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// The T8 snapshot samples (`t8-<sample>-<light|dark>@<1|2>x.png`), each rendered offscreen with the monospaced
/// system font at 13 pt, and the colours each must contain.
enum RenderSnapshotSample: String, CaseIterable, Sendable {
    case vim
    case less
    case gitDiff = "git-diff"
    case vietnamese
    case box
    case styles
    case cursor

    @MainActor
    func render(with renderer: TerminalGridRenderer) throws -> OffscreenCanvas {
        switch self {
        case .vim: try Self.renderRecording(RenderSnapshotRecordings.vim, renderer)
        case .less: try Self.renderRecording(RenderSnapshotRecordings.less, renderer)
        case .gitDiff: try Self.renderRecording(RenderSnapshotRecordings.gitDiff, renderer)
        case .vietnamese: try Self.renderVietnamese(renderer)
        case .box:
            try Self.renderText(
                RenderSnapshotScreens.box, RenderSnapshotScreens.boxColumns, RenderSnapshotScreens.boxRows, renderer
            )
        case .styles:
            try Self.renderText(
                RenderSnapshotScreens.styles, RenderSnapshotScreens.stylesColumns, RenderSnapshotScreens.stylesRows,
                renderer
            )
        case .cursor: try Self.renderCursors(renderer)
        }
    }

    /// Colours the render must contain (exactly, or within `tolerance` for anti-aliased text).
    @MainActor
    func expectedColors(_ renderer: TerminalGridRenderer) -> [(color: TerminalRGB, tolerance: Int)] {
        let palette = renderer.colors.palette
        let text = Self.textTolerance
        switch self {
        case .vim: return [(palette.resolve(.indexed(Self.vimLineNumberColour), role: .foreground), text)]
        case .less: return [(palette.foreground, 0)] // `(END)` in inverse video fills its cells
        case .gitDiff: return [(palette.ansi[1], text), (palette.ansi[2], text)]
        case .vietnamese: return [(palette.ansi[4], 0), (palette.foreground, text)]
        case .box:
            // `░` is the foreground at a quarter opacity over the background (±1 per channel of rounding).
            let lightShade = palette.background.blended(
                toward: palette.foreground, fraction: TerminalBoxLayout.lightShadeOpacity
            )
            return [(palette.foreground, 0), (lightShade, Self.blendTolerance)]
        case .styles: return [(TerminalRGB(red: 255, green: 0, blue: 0), 0), (palette.ansi[1], 0)]
        case .cursor: return [(renderer.colors.cursor, 0)]
        }
    }

    /// Largest channel difference for a colour that only appears in anti-aliased glyphs.
    static let textTolerance = 48
    /// Largest channel difference between a composited shade and the blended colour computed here.
    static let blendTolerance = 2
    /// vim's `LineNr` colour in the recording (`38;5;130`).
    static let vimLineNumberColour: UInt8 = 130

    @MainActor
    private static func canvas(columns: Int, rows: Int, renderer: TerminalGridRenderer) throws -> OffscreenCanvas {
        let size = CGSize(
            width: CGFloat(columns) * renderer.metrics.cellWidth, height: CGFloat(rows) * renderer.metrics.cellHeight
        )
        return try OffscreenCanvas(size: size, scale: renderer.metrics.scale)
    }

    @MainActor
    private static func renderRecording(
        _ checkpoint: RenderSnapshotRecordings.Checkpoint, _ renderer: TerminalGridRenderer
    ) throws -> OffscreenCanvas {
        let frame = try RenderSnapshotRecordings.frame(at: checkpoint)
        let cursor = frame.isCursorVisible
            ? TerminalCursorDrawState(position: frame.cursor, shape: .block, isHollow: false) : nil
        return try RenderTestSupport.draw(frame.renderRows, columns: frame.columns, renderer: renderer, cursor: cursor)
    }

    @MainActor
    private static func renderText(
        _ text: String, _ columns: Int, _ rows: Int, _ renderer: TerminalGridRenderer
    ) throws -> OffscreenCanvas {
        try RenderTestSupport.draw(
            RenderTestSupport.renderRows(text, columns: columns, rows: rows), columns: columns, renderer: renderer
        )
    }

    /// The first step (NFC and NFD in adjacent rows) above the screen after every rewrite step.
    @MainActor
    private static func renderVietnamese(_ renderer: TerminalGridRenderer) throws -> OffscreenCanvas {
        let columns = VietnameseSample.columns, rows = VietnameseSample.rows
        let canvas = try canvas(columns: columns, rows: 2 * rows, renderer: renderer)
        let grid = CGRect(
            x: 0, y: 0,
            width: CGFloat(columns) * renderer.metrics.cellWidth, height: CGFloat(rows) * renderer.metrics.cellHeight
        )
        for (index, text) in [VietnameseSample.steps[0], VietnameseSample.finalScreen].enumerated() {
            let gridRows = RenderTestSupport.renderRows(text, columns: columns, rows: rows)
            canvas.context.saveGState()
            canvas.context.translateBy(x: 0, y: CGFloat(index) * grid.height)
            renderer.draw(rows: gridRows, in: canvas.context, clip: grid, cursor: nil)
            canvas.context.restoreGState()
        }
        return canvas
    }

    /// One row per cursor shape, each drawn with its own cursor at the `x`.
    @MainActor
    private static func renderCursors(_ renderer: TerminalGridRenderer) throws -> OffscreenCanvas {
        let columns = RenderSnapshotScreens.cursorColumns, shapes = RenderSnapshotScreens.cursorRows
        let screenRows = RenderSnapshotScreens.cursorScreenRows
        let rows = RenderTestSupport.renderRows(RenderSnapshotScreens.cursor, columns: columns, rows: screenRows)
        let canvas = try RenderTestSupport.draw(rows, columns: columns, renderer: renderer)
        for (index, sample) in shapes.enumerated() {
            let row = RenderSnapshotScreens.cursorRow(index)
            let engine = TerminalEngine(columns: columns, rows: screenRows)
            let moveTo = "\u{1B}[\(row + 1);\(RenderSnapshotScreens.cursorColumn + 1)H"
            engine.feed(Array("\u{1B}[\(sample.decscusr) q\(moveTo)".utf8))
            let frame = engine.takeFrame()
            let cursor = TerminalCursorDrawState(
                position: frame.cursor, shape: frame.cursorStyle.shape, isHollow: sample.isHollow
            )
            renderer.draw(rows: rows, in: canvas.context, clip: renderer.rowRect(row, columns: columns), cursor: cursor)
        }
        return canvas
    }
}
