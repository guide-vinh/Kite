import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// A grid view that cannot be seen holds no layer surface (brief T17-mem): hidden itself or through an ancestor (a
/// background tab's container), in a miniaturised window or in a covered one (the view's seams; a test cannot show
/// or miniaturise a window). Shown again, its next update draws every row, output that arrived meanwhile included,
/// and the layer equals a full redraw.
@MainActor
@Suite(.mainActorHeavy)
struct TerminalLayerVisibilityTests {
    static let rows = TerminalRealCycleShiftTests.rows
    static let allRows = IndexSet(integersIn: 0 ..< rows)

    /// A scroll and an edit fed while the view cannot be seen.
    static func feedScrollAndEdit(_ feed: (String) -> Void) {
        feed("\r\n" + TerminalScrollShiftPixelTests.line(50))
        feed("\u{1B}7\u{1B}[2;3HỮ\u{1B}8")
        feed("\r\n" + TerminalScrollShiftPixelTests.line(51))
    }

    static func expectReleased(_ view: TerminalGridView, _ comment: Comment? = nil) {
        #expect(view.layerSurfaceBytes == 0, comment)
        #expect(view.layerBacking.store == nil && view.layerBacking.spares.isEmpty, comment)
        #expect(view.layer?.contents == nil, comment)
    }

    static func shown(scale: CGFloat) throws -> RealCycleHost {
        let host = try RealCycleHost(columns: TerminalRealCycleShiftTests.columns, rows: rows, scale: scale)
        TerminalRealCycleShiftTests.fill(host)
        host.displayCycle()
        host.feed("\r\n" + TerminalScrollShiftPixelTests.line(40))
        host.displayCycle()
        #expect(host.view.layerSurfaceBytes > 0)
        return host
    }

    /// Back on screen: the next cycle draws every row and equals a full redraw; then a scroll shifts again.
    static func expectRestored(_ host: RealCycleHost, _ comment: Comment? = nil) throws {
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host, comment) == 0, comment)
        #expect(host.view.lastRedrawnRows == allRows, comment)
        #expect(host.view.layerSurfaceBytes > 0, comment)
        host.feed("\r\n" + TerminalScrollShiftPixelTests.line(52))
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host, comment) == 0, comment)
        #expect(host.view.lastRedrawnRows.count < rows, comment)
    }

    @Test(arguments: RenderTestSupport.scales)
    func hidingTheViewReleasesAndUnhidingDrawsWhatArrivedMeanwhile(scale: CGFloat) throws {
        let host = try Self.shown(scale: scale)
        defer { host.close() }
        host.view.isHidden = true
        Self.expectReleased(host.view, "released at once, before any display cycle")
        Self.feedScrollAndEdit(host.feed)
        host.displayCycle()
        Self.expectReleased(host.view, "frames while hidden make no surface")
        host.view.isHidden = false
        try Self.expectRestored(host, "@\(scale)x")
    }

    /// Hidden and shown again with no output in between (nothing else asks for display): the layer is drawn again.
    /// The occluded window coming back is the same case through the notification.
    @Test(arguments: [false, true])
    func shownAgainWithoutOutputDrawsAgain(occlusion: Bool) throws {
        let host = try Self.shown(scale: 2)
        defer { host.close() }
        if occlusion {
            host.view.isWindowVisible = { _ in false }
            NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: host.window)
        } else {
            host.view.isHidden = true
        }
        host.displayCycle()
        Self.expectReleased(host.view)
        if occlusion {
            host.view.isWindowVisible = { _ in true }
            NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: host.window)
        } else {
            host.view.isHidden = false
        }
        try Self.expectRestored(host, occlusion ? "occlusion" : "hide")
    }

    /// A display cycle that reaches `updateLayer()` while the window is miniaturised or covered (AppKit still
    /// displays such a window) makes no surface.
    @Test(arguments: RenderTestSupport.scales, [
        NSWindow.didMiniaturizeNotification, NSWindow.didChangeOcclusionStateNotification,
    ])
    func aWindowThatCannotBeSeenHoldsNoSurface(scale: CGFloat, notification: NSNotification.Name) throws {
        let host = try Self.shown(scale: scale)
        defer { host.close() }
        let miniaturized = notification == NSWindow.didMiniaturizeNotification
        host.view.isWindowMiniaturized = { _ in miniaturized }
        host.view.isWindowVisible = { _ in false }
        NotificationCenter.default.post(name: notification, object: host.window)
        Self.expectReleased(host.view, "released on \(notification.rawValue)")
        Self.feedScrollAndEdit(host.feed)
        host.displayCycle()
        host.view.updateLayer()
        Self.expectReleased(host.view, "frames and updates while not visible make no surface")
        host.view.isWindowMiniaturized = { _ in false }
        host.view.isWindowVisible = { _ in true }
        let back = miniaturized ? NSWindow.didDeminiaturizeNotification : NSWindow.didChangeOcclusionStateNotification
        NotificationCenter.default.post(name: back, object: host.window)
        try Self.expectRestored(host, "after \(back.rawValue) @\(scale)x")
    }

    /// The app's case: the tab's container (an ancestor) is hidden, then shown again.
    @Test(arguments: RenderTestSupport.scales)
    func aHiddenContainerReleasesItsViewAndShowingItDrawsWhatArrivedMeanwhile(scale: CGFloat) throws {
        let host = try TabbedRealCycleHost(
            tabs: 2, columns: TerminalRealCycleShiftTests.columns, rows: Self.rows, scale: scale, variant: .light
        )
        defer { host.close() }
        host.feed(0, (0 ..< Self.rows).map(TerminalScrollShiftPixelTests.line).joined(separator: "\r\n"))
        host.select(0)
        host.displayCycle()
        #expect(host.views[0].layerSurfaceBytes > 0)
        host.select(1)
        Self.expectReleased(host.views[0], "viewDidHide reached the view through its container")
        Self.feedScrollAndEdit { host.feed(0, $0) }
        host.displayCycle()
        Self.expectReleased(host.views[0], "frames of a background tab make no surface")
        host.select(0)
        #expect(try host.displayAndCompare(0) == 0, "@\(scale)x")
        #expect(host.views[0].lastRedrawnRows == Self.allRows)
        #expect(host.views[0].layerSurfaceBytes > 0)
    }

    /// Ten tabs, each selected in turn and updated, then the first again: only the shown tab holds surfaces, and
    /// the tabs that were never shown never made any.
    @Test func tenTabsHoldOnlyTheShownTabsSurfaces() throws {
        let tabs = 10
        let host = try TabbedRealCycleHost(
            tabs: tabs, columns: TerminalRealCycleShiftTests.columns, rows: Self.rows, scale: 2
        )
        defer { host.close() }
        host.select(0)
        for tab in 0 ..< tabs {
            host.feed(tab, (0 ..< Self.rows).map(TerminalScrollShiftPixelTests.line).joined(separator: "\r\n"))
        }
        host.displayCycle()
        #expect(host.views.dropFirst().allSatisfy { $0.layerSurfaceBytes == 0 }, "background tabs never allocate")
        for tab in 0 ..< tabs {
            host.select(tab)
            host.displayCycle()
            host.feed(tab, "\r\n" + TerminalScrollShiftPixelTests.line(tab))
            host.displayCycle()
        }
        host.select(0)
        #expect(try host.displayAndCompare(0) == 0)
        #expect(host.views[0].layerSurfaceBytes > 0)
        #expect(host.heldSurfaceBytes == host.views[0].layerSurfaceBytes)
        for view in host.views.dropFirst() {
            Self.expectReleased(view)
        }
    }

    /// Leaving the window still drops everything (round B2 behaviour).
    @Test func removingTheViewFromItsWindowReleases() throws {
        let host = try Self.shown(scale: 2)
        defer { host.close() }
        host.window.contentView = nil
        Self.expectReleased(host.view)
        #expect(host.view.backing.store == nil)
    }
}
