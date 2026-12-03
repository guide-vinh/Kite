import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The layer's backing store across changes of what it is drawn for (brief T17 round B5): theme, backing scale and
/// window colour space each redraw every row into new pixels that equal a full redraw; `cacheDisplay` shows the
/// up-to-date layer; the layer cycles through a bounded set of surfaces.
@MainActor
struct TerminalRealCycleFormatTests {
    static let columns = TerminalRealCycleShiftTests.columns
    static let rows = TerminalRealCycleShiftTests.rows
    static let allRows = IndexSet(integersIn: 0 ..< rows)

    static func filledAndShifted(scale: CGFloat? = 2) throws -> RealCycleHost {
        let host = try RealCycleHost(columns: columns, rows: rows, scale: scale)
        TerminalRealCycleShiftTests.fill(host)
        host.displayCycle()
        host.feed("\r\n" + TerminalScrollShiftPixelTests.line(80))
        host.displayCycle()
        #expect(host.view.lastRedrawnRows.count < rows, "the scroll was a shift")
        return host
    }

    @Test func themeChangeRedrawsEverything() throws {
        let host = try Self.filledAndShifted()
        defer { host.close() }
        try host.view.apply(theme: KiteSkyTheme.theme(.dark))
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        #expect(host.view.lastRedrawnRows == Self.allRows)
    }

    /// The window moves to a screen of another scale (the view's seam, then AppKit's backing-properties call).
    @Test(arguments: [(CGFloat(2), CGFloat(1)), (CGFloat(1), CGFloat(2))])
    func backingScaleChangeRedrawsEverything(from: CGFloat, to: CGFloat) throws {
        let host = try Self.filledAndShifted(scale: from)
        defer { host.close() }
        host.view.backingScale = { _ in to }
        host.view.viewDidChangeBackingProperties()
        #expect(host.scale == to)
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0, "\(from)x → \(to)x")
        #expect(host.view.lastRedrawnRows == Self.allRows)
        #expect(host.view.layerBacking.store?.format.scale == to)
        host.feed("\r\n" + TerminalScrollShiftPixelTests.line(81))
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        #expect(host.view.lastRedrawnRows.count < Self.rows, "shifts again at the new scale")
    }

    /// The window's colour space changes. AppKit announces it with `viewDidChangeBackingProperties()` (it does not
    /// for a window that is never shown, so the test makes the call); without the call the next update still sees
    /// the new format. Either way every row is drawn again, into a surface in the new space.
    @Test(.tags(.rendering), .runsRendering, arguments: [true, false])
    func windowColorSpaceChangeRedrawsEverythingInTheNewSpace(announced: Bool) throws {
        let host = try Self.filledAndShifted()
        defer { host.close() }
        let current = host.view.backingColorSpace
        let other = try #require([NSColorSpace.displayP3, .sRGB, .genericRGB].first { $0.cgColorSpace != current })
        host.window.colorSpace = other
        #expect(host.view.backingColorSpace == other.cgColorSpace)
        if announced {
            host.view.viewDidChangeBackingProperties()
        } else {
            host.feed("\r\n" + TerminalScrollShiftPixelTests.line(83))
        }
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        #expect(host.view.lastRedrawnRows == Self.allRows)
        #expect(host.view.layerBacking.store?.format.colorSpace == other.cgColorSpace)
    }

    /// `cacheDisplay` of the view in its window brings the layer up to date first (`updateLayer()`, a change not yet
    /// displayed included) and shows exactly a full redraw; `draw(_:)` is not involved. (Without a window AppKit
    /// still calls `draw(_:)`, which the existing snapshot tests cover.) The view draws at its window's own scale:
    /// `bitmapImageRepForCachingDisplay` sizes the bitmap by the window's backing scale, so a view pinned to another
    /// scale (2x on a 1x CI display) would be resampled into it and never equal a full redraw.
    @Test(.tags(.rendering), .runsRendering) func cacheDisplayShowsTheUpToDateLayer() throws {
        let host = try Self.filledAndShifted(scale: nil)
        defer { host.close() }
        let view = host.view
        host.feed("\r\n" + TerminalScrollShiftPixelTests.line(82))
        let snapshot = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        let expected = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.backing.lastPath = nil
        view.cacheDisplay(in: view.bounds, to: snapshot)
        #expect(view.backing.lastPath == .layerContents)
        #expect(view.lastRedrawnRows.count < Self.rows, "the pending scroll was a shift")
        try Self.drawFullRedraw(of: view, into: expected)
        let length = snapshot.bytesPerRow * snapshot.pixelsHigh
        let same = try #require(snapshot.bitmapData).withMemoryRebound(to: UInt8.self, capacity: length) { mine in
            guard let theirs = expected.bitmapData else {
                return false
            }
            return memcmp(mine, theirs, length) == 0
        }
        #expect(same, "cacheDisplay equals a full redraw")
    }

    /// Consecutive updates show different surfaces (the one shown is never written), out of at most
    /// `maxLayerSurfaces`.
    @Test func updatesAlternateBetweenABoundedSetOfSurfaces() throws {
        let host = try Self.filledAndShifted()
        defer { host.close() }
        var shown: [ObjectIdentifier] = []
        for index in 0 ..< 12 {
            host.feed("\r\n" + TerminalScrollShiftPixelTests.line(index))
            host.displayCycle()
            let contents = try #require(host.view.layer?.contents)
            shown.append(ObjectIdentifier(contents as AnyObject))
        }
        #expect(zip(shown, shown.dropFirst()).allSatisfy { $0 != $1 })
        #expect(Set(shown).count <= TerminalKitLimits.maxLayerSurfaces)
        #expect(host.view.layerBacking.spares.count < TerminalKitLimits.maxLayerSurfaces)
    }

    /// The renderer's full redraw into `rep` through AppKit's bitmap context (in points, not flipped: flip it).
    private static func drawFullRedraw(of view: TerminalGridView, into rep: NSBitmapImageRep) throws {
        let graphics = try #require(NSGraphicsContext(bitmapImageRep: rep))
        let context = graphics.cgContext
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: 0, y: view.bounds.height)
        context.scaleBy(x: 1, y: -1)
        view.renderer.draw(
            rows: view.drawnRows, in: context, clip: view.bounds, cursor: view.drawnCursor,
            markedText: view.drawnMarkedText, selection: view.selectionDrawState, overlay: view.overlayDrawState
        )
        context.flush()
    }
}
