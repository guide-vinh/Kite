import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// A grid view over a new engine, sized to exactly `columns` × `rows` cells at `scale`, drawing with its own
/// `draw(_:)` (backing store, scroll shift) into a persistent bitmap, and the full redraw of the same state to compare
/// with (brief T17 round B2).
@MainActor
final class ScrollShiftHost {
    let engine: TerminalEngine
    let view: TerminalGridView
    /// What the screen shows: every `present()` copies the view's drawing into it.
    let canvas: OffscreenCanvas
    let scale: CGFloat

    init(columns: Int, rows: Int, scale: CGFloat, variant: KiteSkyTheme.Variant = .light) throws {
        engine = TerminalEngine(columns: columns, rows: rows)
        view = try TerminalGridView(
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
        let size = CGSize(width: CGFloat(columns) * metrics.cellWidth, height: CGFloat(rows) * metrics.cellHeight)
        view.setFrameSize(size)
        canvas = try OffscreenCanvas(size: size, scale: scale)
        self.scale = scale
    }

    /// Feeds `text` (UTF-8) and takes one frame, as the display link would.
    func feed(_ text: String) {
        engine.feed(Array(text.utf8))
        view.renderNextFrame()
    }

    /// The view's `draw(_:)` for `rect` (default: the whole view) into the persistent bitmap, as AppKit calls it.
    func present(_ rect: CGRect? = nil) {
        let rect = rect ?? view.bounds
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas.context, flipped: true)
        canvas.context.saveGState()
        canvas.context.clip(to: rect)
        view.draw(rect)
        canvas.context.restoreGState()
    }

    /// The renderer's full redraw of everything the view draws now, into a new bitmap.
    func fullRedraw() throws -> OffscreenCanvas {
        let full = try OffscreenCanvas(size: view.bounds.size, scale: scale)
        view.renderer.draw(
            rows: view.drawnRows, in: full.context, clip: view.bounds, cursor: view.drawnCursor,
            markedText: view.drawnMarkedText, selection: view.selectionDrawState, overlay: view.overlayDrawState
        )
        return full
    }

    /// Presents the whole view, then counts the pixels that differ from a full redraw.
    func presentAndCompare() throws -> Int {
        present()
        return try canvas.differingPixelCount(from: fullRedraw())
    }
}
