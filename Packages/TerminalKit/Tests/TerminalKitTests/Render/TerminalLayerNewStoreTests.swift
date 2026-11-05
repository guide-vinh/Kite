import AppKit
import IOSurface
@testable import TerminalKit
import Testing

/// An update that makes a new layer store (first display, a format change, a restore after a release) draws every row
/// into that store and shows it, with no second surface (brief T17-mem fix round 1): exactly one surface is held, the
/// layer equals a full redraw, the full draw is a barrier in the copy history, and the next update rotates as before.
@MainActor
struct TerminalLayerNewStoreTests {
    static let rows = TerminalRealCycleShiftTests.rows
    static let allRows = IndexSet(integersIn: 0 ..< rows)

    /// Exactly one surface is held, it is the shown one, and its full draw is recorded as a barrier.
    static func expectOneDrawnSurface(_ view: TerminalGridView, _ comment: Comment) throws {
        let store = try #require(view.layerBacking.store, comment)
        let surface = try #require(store.surface, comment)
        #expect(view.layerBacking.spares.isEmpty, comment)
        #expect(view.layerSurfaceBytes == IOSurfaceGetAllocSize(surface), comment)
        #expect(view.layer?.contents as AnyObject? === surface, comment)
        #expect(view.lastRedrawnRows == allRows, comment)
        #expect(view.layerBacking.lastCopiedRows == nil, comment)
        let generation = try #require(store.generation, comment)
        #expect(generation == view.layerBacking.copyHistory.generation, comment)
        #expect(
            view.layerBacking.copyHistory.rowsChanged(since: generation - 1, upTo: generation) == nil,
            "a full draw is a barrier: \(comment)"
        )
    }

    static func filled(scale: CGFloat) throws -> RealCycleHost {
        let host = try RealCycleHost(columns: TerminalRealCycleShiftTests.columns, rows: rows, scale: scale)
        host.view.isLayerStoreInUse = { _ in false }
        TerminalRealCycleShiftTests.fill(host)
        return host
    }

    @Test(arguments: RenderTestSupport.scales)
    func theFirstDisplayDrawsIntoOneSurface(scale: CGFloat) throws {
        let host = try Self.filled(scale: scale)
        defer { host.close() }
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        try Self.expectOneDrawnSurface(host.view, "first display @\(scale)x")
        let first = try #require(host.view.layerBacking.store)
        host.feed("\u{1B}7\u{1B}[2;3HỮ\u{1B}8")
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0, "the next update rotates")
        #expect(host.view.layerBacking.store !== first)
        #expect(host.view.layerBacking.spares.count == 1 && host.view.layerBacking.spares.first === first)
        #expect(host.view.lastRedrawnRows.count < Self.rows, "an edit draws only its rows")
        host.feed("\u{1B}7\u{1B}[4;3H中文\u{1B}8")
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        #expect(host.view.layerBacking.store === first, "two surfaces alternate")
        #expect(host.view.layerBacking.lastCopiedRows != nil, "the first surface is patched, not copied in full")
    }

    @Test(arguments: RenderTestSupport.scales)
    func unhidingDrawsIntoOneSurface(scale: CGFloat) throws {
        let host = try Self.filled(scale: scale)
        defer { host.close() }
        host.displayCycle()
        host.feed("\r\n" + TerminalScrollShiftPixelTests.line(40))
        host.displayCycle()
        #expect(host.view.layerBacking.spares.count == 1, "rotating before the hide")
        host.view.isHidden = true
        TerminalLayerVisibilityTests.feedScrollAndEdit(host.feed)
        host.displayCycle()
        #expect(host.view.layerSurfaceBytes == 0)
        host.view.isHidden = false
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0, "@\(scale)x")
        try Self.expectOneDrawnSurface(host.view, "after unhide @\(scale)x")
    }

    @Test(arguments: [(CGFloat(2), CGFloat(1)), (CGFloat(1), CGFloat(2))])
    func aScaleChangeDrawsIntoOneSurface(from: CGFloat, to: CGFloat) throws {
        let host = try Self.filled(scale: from)
        defer { host.close() }
        host.displayCycle()
        host.feed("\r\n" + TerminalScrollShiftPixelTests.line(41))
        host.displayCycle()
        host.view.backingScale = { _ in to }
        host.view.viewDidChangeBackingProperties()
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0, "\(from)x → \(to)x")
        #expect(host.view.layerBacking.store?.format.scale == to)
        try Self.expectOneDrawnSurface(host.view, "\(from)x → \(to)x")
    }
}
