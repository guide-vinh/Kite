import AppKit
@testable import Kite
import Testing

/// The editor tab strip is the main column's top row (brief 21): in a hosted workspace window the editor text starts
/// under the 40 pt tab band and the 24 pt path bar (Floating Glass piece B; no other row, the hairlines are drawn
/// inside them), the empty space right of the tabs is the window-drag view (AppKit runs the title-bar drag
/// and double-click there) while a tab keeps its clicks, the traffic lights stay left of the strip, and without tabs
/// the row is a plain drag row. Floating Glass (brief 27 round 2): the main column is a floating panel, so "the
/// window's top" is the panel's top, `Layout.shellMainPanelInsets.top` below it (and its right edge as far in).
@MainActor
struct EditorTopRowTests {
    private static let panelTop = Layout.shellMainPanelInsets.top
    private static let panelRight = Layout.shellMainPanelInsets.right

    /// Floating Glass piece B: the tab band (40 pt) and the path bar (24 pt) sit above the editor text.
    @Test func editorTextStartsUnderTheTabBandAndThePathBar() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        #expect(harness.workspace.editorTabs.activeEditor?.document?.headerNotice == nil) // No notice banner.
        // Exact: band and path bar have their hairlines inside, and nothing sits between them and the editor.
        let top = Self.panelTop + Layout.editorTabBandHeight.base + Layout.breadcrumbHeight.base
        #expect(EditorTopProbe.textAreaTop(in: harness.window) == top)
        let firstLine = try #require(EditorTopProbe.firstLineTop(in: harness.window))
        #expect(firstLine > top)
        // Only the text container inset above it.
        #expect(firstLine < top + Layout.barMinHeight.base)
        await harness.close()
    }

    @Test func emptySpaceRightOfTheTabIsTheDragViewInTheTopRow() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = harness.window
        let geometry = try #require(TitlebarGeometry(window: window))
        let editor = try harness.editorFrame()
        let drag = try #require(harness.dragViews().first)
        // Every drag view of the row lies in the band (the strip right of the tab, and behind the chips and buttons).
        #expect(harness.dragViews().allSatisfy { $0.frame.maxY <= window.frame.height - Self.panelTop })
        #expect(drag.frame.maxY == window.frame.height - Self.panelTop)
        #expect(drag.frame.height == geometry.rowHeight)
        // Right of the tab (at least its minimum width), left of the Info button, and not empty.
        #expect(drag.frame.minX >= editor.minX + Layout.editorTabMinWidth.base)
        #expect(drag.frame.maxX < editor.maxX)
        #expect(drag.frame.width > Layout.editorTabMaxWidth.base)
        // The window's own hit test reaches it there (nothing above it takes the click), but not on the tab.
        #expect(harness.hit(at: NSPoint(x: drag.frame.midX, y: drag.frame.midY)) === drag.view)
        let tabPoint = try harness.topRowPoint(x: editor.minX + Layout.editorTabMinWidth.base / 2)
        let tabHit = try #require(harness.hit(at: tabPoint))
        #expect(!(tabHit is WindowDragView))
        // The tab's content gets it, not the title bar's own views (the toolbar title once covered the row).
        #expect(try tabHit.isDescendant(of: #require(window.contentView)))
        await harness.close()
    }

    /// What Kite controls of the title-bar behaviour (AppKit runs the drag and the system's double-click action, so
    /// the outcome on empty space follows a machine setting and is not asserted): the window's hit test at empty strip
    /// space reaches the drag view, which lets AppKit move the window; a double-click on the tab (events through
    /// `NSWindow.sendEvent`) leaves the window's frame unchanged and does not minimize it.
    @Test func emptyStripSpaceActsAsTheTitleBarAndADoubleClickOnATabDoesNot() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = harness.window
        window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let drag = try #require(harness.dragViews().first)
        let hit = try harness.hit(at: harness.topRowPoint(x: drag.frame.midX))
        #expect(hit === drag.view)
        #expect(hit?.mouseDownCanMoveWindow == true)
        let editor = try harness.editorFrame()
        let original = window.frame
        try harness.doubleClick(at: harness.topRowPoint(x: editor.minX + Layout.editorTabMinWidth.base / 2))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(window.frame == original)
        #expect(!window.isMiniaturized)
        await harness.close()
    }

    @Test func trafficLightsStayLeftOfTheTabStrip() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let zoomButton = try #require(harness.window.standardWindowButton(.zoomButton))
        let zoomFrame = zoomButton.convert(zoomButton.bounds, to: nil)
        #expect(try zoomFrame.maxX < harness.editorFrame().minX)
        await harness.close()
    }

    @Test func withoutTabsTheTopRowIsAPlainDragRow() async throws {
        let harness = try await TopRowHarness.make(opensFile: false)
        let window = harness.window
        let geometry = try #require(TitlebarGeometry(window: window))
        #expect(harness.workspace.editorTabs.tabs.isEmpty)
        #expect(EditorTopProbe.textView(in: window) == nil)
        let drag = try #require(harness.dragViews().first)
        #expect(drag.frame.maxY == window.frame.height - Self.panelTop)
        #expect(drag.frame.height == geometry.rowHeight)
        // Up to the terminal panel's toggle (TERMHIDE), the row's only button without a tab.
        let toggle = Layout.iconButtonSize.base + Layout.editorTabBandTrailingInset.base
        #expect(drag.frame.maxX == window.frame.width - Self.panelRight - toggle)
        let zoomButton = try #require(window.standardWindowButton(.zoomButton))
        #expect(zoomButton.convert(zoomButton.bounds, to: nil).maxX < drag.frame.minX)
        // The project summary's background reaches up into the row, but the row is on top: the drag view is hit.
        #expect(harness.hit(at: NSPoint(x: drag.frame.midX, y: drag.frame.midY)) === drag.view)
        await harness.close()
    }
}
