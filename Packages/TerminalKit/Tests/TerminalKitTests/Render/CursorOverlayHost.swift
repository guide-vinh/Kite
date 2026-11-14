import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// A grid view over a new engine, exactly `columns` × `rows` cells at `scale`, with its cursor blinking (the view's
/// key-window seam says the window is key, Reduce Motion is off), for the cursor overlay tests (brief T17 round B4).
/// Draws what the screen would show: the view's content, then the overlay where AppKit composites it.
@MainActor
final class CursorOverlayHost {
    let engine: TerminalEngine
    let view: TerminalGridView
    let scale: CGFloat
    let window: NSWindow
    private let size: CGSize

    var overlay: TerminalCursorOverlayView {
        view.cursorOverlay
    }

    /// The overlay is on screen and opaque (the "on" half of the blink).
    var isOverlayShown: Bool {
        !overlay.isHidden && overlay.alphaValue > 0
    }

    init(columns: Int, rows: Int, scale: CGFloat, reduceMotion: Bool = false) throws {
        engine = TerminalEngine(columns: columns, rows: rows)
        view = try TerminalGridView(
            engine: engine,
            fontName: TerminalTestSupport.missingFontName,
            fontSize: RenderTestSupport.fontSize,
            theme: KiteSkyTheme.theme(.light),
            logger: TerminalTestSupport.logger,
            reduceMotion: { reduceMotion },
            workspaceNotifications: NotificationCenter()
        )
        ScrollerStylePin.pin(view)
        // A window that is never ordered on screen, so `needsDisplay` and hit testing behave as in the app.
        _ = NSApplication.shared
        window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.renderer.apply(fonts: RenderTestSupport.fonts(), scale: scale)
        let metrics = view.renderer.metrics
        size = CGSize(width: CGFloat(columns) * metrics.cellWidth, height: CGFloat(rows) * metrics.cellHeight)
        window.setContentSize(size)
        self.scale = scale
        // Focused as in the app: the blink runs only while the view has the keys (brief 50 W3, L3).
        window.makeFirstResponder(view)
        setWindowKey(true)
    }

    /// Stand-in for the window becoming key or resigning (tests never make a real window key).
    func setWindowKey(_ isKey: Bool) {
        view.isWindowKey = { _ in isKey }
        view.updateWindowKeyState()
    }

    /// Stops the blink timer (a repeating main run loop timer) and drops the window.
    func close() {
        setWindowKey(false)
        window.contentView = nil
    }

    /// Feeds `text` (UTF-8) and takes one frame, as the display link would.
    func feed(_ text: String) {
        engine.feed(Array(text.utf8))
        view.renderNextFrame()
    }

    /// The view's own `draw(_:)` of everything (backing store), without the overlay.
    func drawContent() throws -> OffscreenCanvas {
        let canvas = try OffscreenCanvas(size: size, scale: scale)
        draw(into: canvas) { view.draw(view.bounds) }
        return canvas
    }

    /// The content with the overlay composited where it is, when it is shown.
    func drawScreen() throws -> OffscreenCanvas {
        let canvas = try drawContent()
        guard isOverlayShown else {
            return canvas
        }
        let origin = overlay.frame.origin
        draw(into: canvas) {
            canvas.context.translateBy(x: origin.x, y: origin.y)
            overlay.draw(overlay.bounds)
        }
        return canvas
    }

    /// A full redraw of the same rows by the renderer, with `cursor`.
    func fullRedraw(cursor: TerminalCursorDrawState?) throws -> OffscreenCanvas {
        try RenderTestSupport.draw(
            view.drawnRows, columns: engine.gridSize.columns, renderer: view.renderer, cursor: cursor
        )
    }

    /// The live cursor as the "on" half of the blink draws it: a solid block.
    func blockCursor() -> TerminalCursorDrawState {
        TerminalCursorDrawState(position: view.cursor, shape: .block, isHollow: false)
    }

    private func draw(into canvas: OffscreenCanvas, _ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas.context, flipped: true)
        canvas.context.saveGState()
        body()
        canvas.context.restoreGState()
    }
}
