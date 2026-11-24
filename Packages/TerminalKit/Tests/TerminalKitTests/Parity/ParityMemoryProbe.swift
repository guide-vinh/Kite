import AppKit
import IOSurface
@testable import TerminalCore
@testable import TerminalKit

/// What each engine's view holds after the parity stream (brief KE-E items 1 and 2), as report rows: the Kite view's
/// own pixel stores and the engine's own bytes; the SwiftTerm view's layer contents. Plus the fairness probe: the
/// region growth when each view is made to fill its layer as a shown window's display pass would.
@MainActor
enum ParityMemoryProbe {
    private static let mib = TermPerfReport.bytesPerMebibyte

    /// The Kite view's stores and the engine's grids and scrollback, MiB.
    static func kiteRows(_ agent: KiteAgentEngine) -> [(String, Double)] {
        let view = agent.gridView
        let plain = view.backing.store.map { Double($0.context.bytesPerRow * $0.format.pixelHeight) } ?? 0
        let engine = agent.engine.withState { state in
            let screen = state.emulator.screen
            return (
                grid: gridBytes(screen.grid),
                inactive: gridBytes(screen.inactiveGrid),
                scrollback: Double(screen.scrollback.byteCount),
                alternate: screen.isAlternateScreenActive
            )
        }
        return [
            ("kite-plain-store-mib", plain / mib),
            ("kite-layer-surfaces-mib", Double(view.layerSurfaceBytes) / mib),
            ("kite-shown-grid-mib", engine.grid / mib),
            ("kite-inactive-grid-mib", engine.inactive / mib),
            ("kite-scrollback-mib", engine.scrollback / mib),
            ("kite-alternate-active", engine.alternate ? 1 : 0),
        ]
    }

    /// What SwiftTerm's layer holds: 1 when it has contents, and the IOSurface's bytes when the contents is one.
    static func swiftTermRows(_ agent: SwiftTermAgentEngine, prefix: String = "") -> [(String, Double)] {
        let contents = agent.terminalView.layer?.contents
        let surfaceBytes = (contents as? IOSurface).map { Double($0.allocationSize) }
        return [
            ("\(prefix)swiftterm-layer-has-contents", contents == nil ? 0 : 1),
            ("\(prefix)swiftterm-layer-iosurface-mib", (surfaceBytes ?? 0) / mib),
        ]
    }

    /// The fairness probe: `view` moved into a window that has its window-server window (`deferred: false`, never
    /// ordered on screen, as `RealCycleHost`), marked dirty and taken through AppKit's display cycle
    /// (`displayIfNeeded()` + `CATransaction.flush()`), so each engine fills the layer a shown window would. Returns
    /// the region growth from `start` and the window, which the caller keeps while it reads.
    static func realCycleRows(
        _ view: NSView, since start: TermPerfRegions, prefix: String
    ) -> (rows: [(String, Double)], window: NSWindow) {
        let window = FixedScaleWindow(scale: KiteAgentEngine.scale, size: view.frame.size, deferred: false)
        autoreleasepool {
            window.contentView = view
            view.needsDisplay = true
            window.displayIfNeeded()
            CATransaction.flush()
        }
        let rows = TermPerfRegions.read()?.mebibytes(since: start, prefix: prefix) ?? []
        return (rows, window)
    }

    private nonisolated static func gridBytes(_ grid: ContiguousArray<TerminalRow>) -> Double {
        Double(grid.reduce(0) { $0 + $1.cells.capacity * MemoryLayout<TerminalCell>.stride })
    }
}
