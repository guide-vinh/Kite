import AppKit
import QuartzCore
import TerminalCore
@testable import TerminalKit
import Testing

/// A grid view over a new engine as the content view of a window that is never ordered on screen, exactly `columns` ×
/// `rows` cells, drawn by AppKit's own display cycle (`displayIfNeeded()` then `CATransaction.flush()`), not by calling
/// `draw(_:)` (brief T17 round B5). The window is never made key, ordered front or activated.
@MainActor
final class RealCycleHost {
    let engine: TerminalEngine
    let view: TerminalGridView
    let window: NSWindow

    /// - Parameter scale: the backing scale the view uses (the view's seam); nil keeps the window's own.
    init(
        columns: Int, rows: Int, scale: CGFloat? = nil, variant: KiteSkyTheme.Variant = .light,
        reduceMotion: Bool = true
    ) throws {
        _ = NSApplication.shared
        engine = TerminalEngine(columns: columns, rows: rows)
        view = try TerminalGridView(
            engine: engine,
            fontName: TerminalTestSupport.missingFontName,
            fontSize: RenderTestSupport.fontSize,
            theme: KiteSkyTheme.theme(variant),
            logger: TerminalTestSupport.logger,
            reduceMotion: { reduceMotion },
            workspaceNotifications: NotificationCenter()
        )
        ScrollerStylePin.pin(view)
        window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        if let scale {
            view.backingScale = { _ in scale }
        }
        view.isWindowVisible = { _ in true } // stands for a window on screen (brief T17-mem)
        window.contentView = view
        view.viewDidChangeBackingProperties()
        let metrics = view.renderer.metrics
        window.setContentSize(CGSize(
            width: CGFloat(columns) * metrics.cellWidth, height: CGFloat(rows) * metrics.cellHeight
        ))
    }

    /// The scale the view draws at.
    var scale: CGFloat {
        view.renderer.metrics.scale
    }

    /// Feeds `text` (UTF-8) and takes one frame, as the display link would.
    func feed(_ text: String) {
        engine.feed(Array(text.utf8))
        view.renderNextFrame()
    }

    /// One pass of AppKit's display cycle: the window displays what is invalid and Core Animation commits.
    func displayCycle() {
        window.displayIfNeeded()
        CATransaction.flush()
    }

    /// Drops the window (stops the blink timer).
    func close() {
        window.contentView = nil
    }

    /// What the layer shows after the cycle (`CALayer.render(in:)`), in the colour space the store uses.
    func snapshot() throws -> ColorSpaceCanvas {
        try Self.snapshot(of: view)
    }

    /// The renderer's full redraw of what the view draws now, cursor included, in the same colour space.
    func fullRedraw() throws -> ColorSpaceCanvas {
        try Self.fullRedraw(of: view)
    }

    /// What `view`'s layer shows (`CALayer.render(in:)`), in the colour space its store uses.
    static func snapshot(of view: TerminalGridView) throws -> ColorSpaceCanvas {
        let canvas = try ColorSpaceCanvas(
            size: view.bounds.size, scale: view.renderer.metrics.scale, space: view.backingColorSpace
        )
        guard let layer = view.layer else {
            Issue.record("the grid view has no layer")
            return canvas
        }
        // The grid's own pixels only: the "new output below" pill (KX-05) is an overlay subview, not grid drawing.
        let pill = view.newOutputPill.layer
        let pillWasHidden = pill?.isHidden ?? true
        pill?.isHidden = true
        defer { pill?.isHidden = pillWasHidden }
        layer.render(in: canvas.context)
        return canvas
    }

    /// The renderer's full redraw of what `view` draws now, cursor included, in the same colour space.
    static func fullRedraw(of view: TerminalGridView) throws -> ColorSpaceCanvas {
        let canvas = try ColorSpaceCanvas(
            size: view.bounds.size, scale: view.renderer.metrics.scale, space: view.backingColorSpace
        )
        view.renderer.draw(
            rows: view.drawnRows, in: canvas.context, clip: view.bounds, cursor: view.drawnCursor,
            markedText: view.drawnMarkedText, selection: view.selectionDrawState, overlay: view.overlayDrawState
        )
        return canvas
    }

    /// Runs the display cycle, then counts the pixels of the layer that differ from a full redraw.
    func displayAndCompare() throws -> Int {
        displayCycle()
        return try snapshot().differingPixelCount(from: fullRedraw())
    }
}
