import AppKit
@testable import Kite
import Testing

/// The editor tab strip is the main column's top row (brief 21): in a hosted workspace window the editor text starts
/// one traffic-light row below the window's top edge (no empty band, no header row; the strip's bottom hairline is
/// drawn inside the row), the empty space right of the tabs is the window-drag view (double-click runs the title-bar
/// action) while a tab keeps its clicks, the traffic lights stay left of the strip, and without tabs the row is a
/// plain drag row.
@MainActor
struct EditorTopRowTests {
    @Test func editorTextStartsOneTitlebarRowBelowTheWindowTop() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let geometry = try #require(TitlebarGeometry(window: harness.window))
        #expect(harness.workspace.editorTabs.activeEditor?.document?.headerNotice == nil) // No notice banner.
        // Exact: the strip is `rowHeight` tall with its hairline inside, and nothing sits between it and the editor.
        #expect(EditorTopProbe.textAreaTop(in: harness.window) == geometry.rowHeight)
        let firstLine = try #require(EditorTopProbe.firstLineTop(in: harness.window))
        #expect(firstLine > geometry.rowHeight)
        #expect(firstLine < geometry.rowHeight + Layout.barMinHeight) // Only the text container inset above it.
        await harness.close()
    }

    @Test func emptySpaceRightOfTheTabIsTheDragViewInTheTopRow() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = harness.window
        let geometry = try #require(TitlebarGeometry(window: window))
        let editor = try harness.editorFrame()
        let drag = try #require(harness.dragViews().first)
        #expect(harness.dragViews().count == 1)
        #expect(drag.frame.maxY == window.frame.height)
        #expect(drag.frame.height == geometry.rowHeight)
        // Right of the tab (at least its minimum width), left of the Info button, and not empty.
        #expect(drag.frame.minX >= editor.minX + Layout.editorTabMinWidth)
        #expect(drag.frame.maxX < editor.maxX)
        #expect(drag.frame.width > Layout.editorTabMaxWidth)
        // The window's own hit test reaches it there (nothing above it takes the click), but not on the tab.
        #expect(harness.hit(at: NSPoint(x: drag.frame.midX, y: drag.frame.midY)) === drag.view)
        let tabPoint = try harness.topRowPoint(x: editor.minX + Layout.editorTabMinWidth / 2)
        let tabHit = try #require(harness.hit(at: tabPoint))
        #expect(!(tabHit is WindowDragView))
        // The tab's content gets it, not the title bar's own views (the toolbar title once covered the row).
        #expect(try tabHit.isDescendant(of: #require(window.contentView)))
        await harness.close()
    }

    /// A double-click (events through `NSWindow.sendEvent`) on empty strip space runs the system's title-bar action
    /// exactly once (AppKit runs it; the drag view adds nothing, so a zoom is not undone by a second one); on the
    /// tab it runs nothing. The expected outcome follows this machine's setting, so the test holds for any of them.
    @Test func doubleClickOnEmptyStripSpaceRunsTheTitlebarAction() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = harness.window
        window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let drag = try #require(harness.dragViews().first)
        let editor = try harness.editorFrame()
        let original = window.frame
        try harness.doubleClick(at: harness.topRowPoint(x: editor.minX + Layout.editorTabMinWidth / 2))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(window.frame == original)
        #expect(!window.isMiniaturized)
        try harness.doubleClick(at: harness.topRowPoint(x: drag.frame.midX))
        switch TitlebarDoubleClickAction.current() {
        case .zoom:
            #expect(await Poll.until { window.frame != original })
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            #expect(window.frame != original) // Still zoomed: the action ran once, not twice.
        case .minimize:
            #expect(await Poll.until { window.isMiniaturized })
        case .none:
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            #expect(window.frame == original)
        }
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
        #expect(drag.frame.maxY == window.frame.height)
        #expect(drag.frame.height == geometry.rowHeight)
        #expect(drag.frame.maxX == window.frame.width) // The whole main column's row.
        let zoomButton = try #require(window.standardWindowButton(.zoomButton))
        #expect(zoomButton.convert(zoomButton.bounds, to: nil).maxX < drag.frame.minX)
        // The project summary's background reaches up into the row, but the row is on top: the drag view is hit.
        #expect(harness.hit(at: NSPoint(x: drag.frame.midX, y: drag.frame.midY)) === drag.view)
        await harness.close()
    }
}
