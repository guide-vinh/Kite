import AppKit
@testable import TerminalCore
@testable import TerminalKit
import Testing

/// The Kite engine's view for the parity stream (brief KE-B): a real `TerminalEngine` and `TerminalGridView`
/// (`KiteAgentEngine`, 120 × 40, 10 000 lines, Menlo 13, window at 2× that is never ordered on screen). Per frame:
/// `feed` = `TerminalEngine.feed(chunk)`; `render` = what one display-link tick does, as T17 drives it
/// (`TermPerfSessionHost.presentFrame`): `renderNextFrame()`, then the view's `draw(_:)` for the union of the rects
/// it invalidated, into an offscreen bitmap at the window's scale.
@MainActor
final class ParityKiteViewDriver {
    let agent: KiteAgentEngine
    private let canvas: OffscreenCanvas
    private(set) var drawnFrames = 0

    init() throws {
        agent = try KiteAgentEngine(
            size: AgentEngineSize(
                columns: ParityStream.columns, rows: ParityStream.rows, scrollbackLines: ParityStream.scrollbackLines
            ),
            variant: .dark, fontName: AgentEngines.menloFontName
        )
        canvas = try OffscreenCanvas(size: agent.gridView.bounds.size, scale: KiteAgentEngine.scale)
    }

    /// One frame: returns (feed, render) in ms of main-thread CPU.
    func frame(_ chunk: [UInt8]) -> (feed: Double, render: Double) {
        autoreleasepool {
            let start = ParityFrameTimes.threadMilliseconds()
            agent.engine.feed(chunk)
            let fed = ParityFrameTimes.threadMilliseconds()
            agent.gridView.renderNextFrame()
            draw()
            return (fed - start, ParityFrameTimes.threadMilliseconds() - fed)
        }
    }

    private func draw() {
        let rect = agent.gridView.lastInvalidatedRects.reduce(CGRect.null) { $0.union($1) }
        guard !rect.isNull, !rect.isEmpty else {
            return
        }
        drawnFrames += 1
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas.context, flipped: true)
        canvas.context.saveGState()
        canvas.context.clip(to: rect)
        agent.gridView.draw(rect)
        canvas.context.restoreGState()
    }

    /// The engine's own scrollback byte count (`TerminalScrollback.byteCount`).
    var scrollbackBytes: Int {
        agent.engine.withState { $0.emulator.screen.scrollback.byteCount }
    }

    var scrollbackLines: Int {
        agent.engine.scrollbackCount
    }
}
