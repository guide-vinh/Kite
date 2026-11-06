import AppKit
@testable import Kite
import Testing

/// Clicks on Quick Open's scrim through the window's normal event path (`NSWindow.sendEvent`, `TopRowHarness.click`):
/// anywhere on it, the title-bar row included, a click dismisses Quick Open without activating the tab under it,
/// moving or zooming the window; a click on the card's field does not dismiss (brief 23).
@MainActor
struct QuickOpenScrimClickTests {
    /// The tab list and the active tab, to compare before and after a click.
    private struct TabsSnapshot: Equatable {
        let tabs: [TabState]
        let activeID: UUID?

        @MainActor
        init(_ workspace: WorkspaceViewModel) {
            tabs = workspace.editorTabs.tabs.map { TabState(id: $0.id, url: $0.url, isPreview: $0.isPreview) }
            activeID = workspace.editorTabs.activeTabID
        }
    }

    private struct TabState: Equatable {
        let id: UUID
        let url: URL
        let isPreview: Bool
    }

    private static func presentedHarness() async throws -> TopRowHarness {
        let harness = try await TopRowHarness.make(opensFile: true)
        harness.window.orderFront(nil)
        try await harness.presentQuickOpen()
        return harness
    }

    @Test func aClickOnTheScrimOverTheTabDismissesWithoutTouchingTheTabsOrTheWindow() async throws {
        let harness = try await Self.presentedHarness()
        let window = harness.window
        let tabs = TabsSnapshot(harness.workspace)
        let frame = window.frame
        #expect(!tabs.tabs.isEmpty)
        try harness.click(at: harness.topRowPoint(x: harness.editorFrame().minX + Layout.editorTabMinWidth.base / 2))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(!harness.workspace.quickOpen.isPresented)
        #expect(TabsSnapshot(harness.workspace) == tabs)
        #expect(window.frame == frame)
        await harness.close()
    }

    /// Empty strip space is the window-drag view (title-bar behaviour) while Quick Open is not shown; with it shown, a
    /// click there dismisses, and a double-click neither zooms nor minimizes the window.
    @Test func aClickOrDoubleClickOnTheScrimOverEmptyStripSpaceOnlyDismisses() async throws {
        let harness = try await Self.presentedHarness()
        let window = harness.window
        let drag = try #require(harness.dragViews().first)
        let point = try harness.topRowPoint(x: drag.frame.midX)
        let frame = window.frame
        try harness.click(at: point)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(!harness.workspace.quickOpen.isPresented)
        #expect(window.frame == frame)
        try await harness.presentQuickOpen()
        #expect(harness.workspace.quickOpen.isPresented)
        try harness.doubleClick(at: point)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(!harness.workspace.quickOpen.isPresented)
        #expect(window.frame == frame)
        #expect(!window.isMiniaturized)
        await harness.close()
    }

    @Test func aClickOnTheScrimBelowTheRowDismisses() async throws {
        let harness = try await Self.presentedHarness()
        let drag = try #require(harness.dragViews().first)
        let belowRow = try NSPoint(x: drag.frame.midX, y: harness.topRowPoint(x: 0).y - drag.frame.height)
        try harness.click(at: belowRow)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(!harness.workspace.quickOpen.isPresented)
        await harness.close()
    }

    @Test func aClickOnTheCardsFieldDoesNotDismiss() async throws {
        let harness = try await Self.presentedHarness()
        let field = try #require(TopRowHarness.firstView(of: FocusOnAppearTextField.self, in: harness.window))
        let fieldFrame = field.convert(field.bounds, to: nil)
        try harness.click(at: NSPoint(x: fieldFrame.midX, y: fieldFrame.midY))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(harness.workspace.quickOpen.isPresented)
        #expect(harness.quickOpenScrim() != nil)
        await harness.close()
    }
}
