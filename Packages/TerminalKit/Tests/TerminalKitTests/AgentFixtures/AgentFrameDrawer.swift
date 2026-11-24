import AppKit
@testable import TerminalKit
import Testing

/// Draws what one streaming frame changed, as the app would, into an offscreen bitmap (step 50 X1b, A9):
/// - Kite: the view's `draw(_:)` for the rects the last frame invalidated (as `TermPerfSessionHost.presentFrame`),
///   or for the whole view (`full`);
/// - SwiftTerm: the whole view through `cacheDisplay` (its own dirty rows are only known to its private display
///   timer), so its number is an upper bound.
@MainActor
final class AgentFrameDrawer {
    private let engine: any AgentTestEngine
    private let rep: NSBitmapImageRep
    private let canvas: OffscreenCanvas

    init(_ engine: any AgentTestEngine) throws {
        self.engine = engine
        rep = try #require(engine.view.bitmapImageRepForCachingDisplay(in: engine.view.bounds))
        canvas = try OffscreenCanvas(size: engine.view.bounds.size, scale: KiteAgentEngine.scale)
    }

    func draw(full: Bool = false) {
        guard let kite = engine as? KiteAgentEngine, !full else {
            engine.view.cacheDisplay(in: engine.view.bounds, to: rep)
            return
        }
        let rect = kite.gridView.lastInvalidatedRects.reduce(CGRect.null) { $0.union($1) }
        guard !rect.isNull, !rect.isEmpty else {
            return
        }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas.context, flipped: true)
        canvas.context.saveGState()
        canvas.context.clip(to: rect)
        kite.gridView.draw(rect)
        canvas.context.restoreGState()
    }
}
