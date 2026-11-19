import AppKit
@testable import TerminalKit
import Testing

/// A view whose layer shows its own surface keeps no second, bitmap store (brief KE-E): a direct `draw(_:)` into a
/// bitmap context (as the parity driver draws, `ParityKiteViewDriver`) makes one, the next layer update drops it, and
/// the next such draw makes a new one and draws every row.
@MainActor
struct TerminalLayerBitmapStoreTests {
    /// `draw(_:)` of the whole view into a bitmap of the view's scale.
    private static func drawIntoBitmap(_ view: TerminalGridView) throws {
        let canvas = try OffscreenCanvas(size: view.bounds.size, scale: view.renderer.metrics.scale)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas.context, flipped: true)
        view.draw(view.bounds)
    }

    @Test(arguments: RenderTestSupport.scales)
    func aLayerUpdateDropsTheBitmapStore(scale: CGFloat) throws {
        let host = try TerminalLayerNewStoreTests.filled(scale: scale)
        defer { host.close() }
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        try Self.drawIntoBitmap(host.view)
        #expect(host.view.backing.lastPath == .backingStore)
        #expect(host.view.backing.store != nil, "a bitmap draw goes through the bitmap store")
        host.feed("\u{1B}7\u{1B}[2;3HỮ\u{1B}8")
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0, "@\(scale)x")
        #expect(host.view.backing.store == nil, "the layer update drops the bitmap store")
        #expect(host.view.layerBacking.store != nil, "the layer keeps its own surface")
        try Self.drawIntoBitmap(host.view)
        #expect(host.view.backing.store != nil)
        #expect(host.view.lastRedrawnRows == TerminalLayerNewStoreTests.allRows, "a new bitmap store is drawn in full")
    }

    @Test func aLayerUpdateWithNoBitmapStoreChangesNothing() throws {
        let host = try TerminalLayerNewStoreTests.filled(scale: 2)
        defer { host.close() }
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        host.feed("\u{1B}7\u{1B}[2;3HỮ\u{1B}8")
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        #expect(host.view.backing.store == nil)
        #expect(host.view.lastRedrawnRows.count < TerminalLayerNewStoreTests.rows, "an edit still draws only its rows")
    }
}
