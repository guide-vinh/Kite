import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// A real `KiteTerminalSession` (real PTY, the system `sh` without rc files, a fresh temp HOME) whose
/// `TerminalGridView` is the content view and first responder of an `NSWindow` that is never ordered on screen, for
/// the end-to-end measurements (brief T17 M2, M3, M8).
///
/// The view's `CADisplayLink` does not tick for a window that is not on screen, and AppKit does not draw such a
/// window. `presentFrame()` stands in for one tick: exactly the method the link calls (`renderNextFrame()`), then the
/// view's own `draw(_:)` for the rect it invalidated, into an offscreen bitmap at the window's backing scale.
@MainActor
final class TermPerfSessionHost {
    let directory: URL
    let session: KiteTerminalSession
    let window: NSWindow
    /// Coalesced wakes seen by the view (its `onWake`, chained after the session's own).
    private(set) var wakeCount = 0
    private let canvas: OffscreenCanvas

    var view: TerminalGridView {
        session.gridView
    }

    /// A session whose grid is `columns` × `rows` at the test font (not started).
    init(columns: Int, rows: Int) throws {
        _ = NSApplication.shared
        directory = try TerminalTestSupport.makeTemporaryDirectory()
        session = try KiteSessionTestSupport.shellSession(in: directory)
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: KiteSessionTestSupport.viewSize),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        // As on screen, so AppKit's display of the window still updates the layer as in T17's runs (brief T17-mem).
        session.gridView.isWindowVisible = { _ in true }
        window.contentView = session.gridView
        let metrics = session.gridView.renderer.metrics
        let size = NSSize(width: CGFloat(columns) * metrics.cellWidth, height: CGFloat(rows) * metrics.cellHeight)
        window.setContentSize(size)
        window.makeFirstResponder(session.gridView)
        canvas = try OffscreenCanvas(size: size, scale: window.backingScaleFactor)
        let sessionWake = session.gridView.onWake
        session.gridView.onWake = { [weak self] in
            sessionWake?()
            self?.wakeCount += 1
        }
    }

    /// Starts the shell and waits until the spawn returned.
    func start() async throws {
        try await KiteSessionTestSupport.startAndWait(session)
    }

    /// Ends the shell, drops the window and removes the temp directory.
    func close() {
        session.terminate()
        window.orderOut(nil)
        window.contentView = nil
        try? FileManager.default.removeItem(at: directory) // test cleanup; a leftover temp dir is harmless
    }

    /// One display-link tick: when the link would run (output woke it), takes the frame and draws what it
    /// invalidated with the view's `draw(_:)`. Returns whether a frame was drawn.
    @discardableResult
    func presentFrame() -> Bool {
        guard !view.isDisplayLinkPaused else {
            return false
        }
        view.renderNextFrame()
        guard !view.isDisplayLinkPaused else {
            return false // the frame was empty: the link paused itself
        }
        draw(view.lastInvalidatedRects.reduce(CGRect.null) { $0.union($1) })
        return true
    }

    /// The view's `draw(_:)` for `rect`, into the offscreen bitmap, as AppKit would call it.
    func draw(_ rect: CGRect) {
        guard !rect.isNull, !rect.isEmpty else {
            return
        }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas.context, flipped: true)
        canvas.context.saveGState()
        canvas.context.clip(to: rect)
        view.draw(rect)
        canvas.context.restoreGState()
    }

    /// The text of the cell at `position` in the view's rows (empty outside the grid).
    func text(at position: TerminalCursorPosition) -> String {
        guard view.rows.indices.contains(position.row) else {
            return ""
        }
        let row = view.rows[position.row].row
        guard row.cells.indices.contains(position.column) else {
            return ""
        }
        return row.text(of: row.cells[position.column])
    }

    /// Whether a row the view holds contains `marker`.
    func rowsContain(_ marker: String) -> Bool {
        view.rows.contains { renderRow in
            renderRow.row.cells.map { renderRow.row.text(of: $0) }.joined().contains(marker)
        }
    }
}
