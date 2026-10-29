import AppKit
@testable import Kite
import Testing

@MainActor
struct WorkspaceSplitCoordinatorTests {
    /// Allowed difference between a pane's size and the stored size (pixel rounding).
    private let tolerance: CGFloat = 1
    /// Offset from the defaults, so the test cannot pass by accident with the default sizes.
    private let storedOffset: Double = 60
    /// How much the window grows in the resize test, in both directions.
    private let windowGrowth: CGFloat = 150
    private var storedSidebarWidth: Double {
        Layout.sidebarDefaultWidth + storedOffset
    }

    private var storedBottomHeight: Double {
        Layout.bottomPanelDefaultHeight + storedOffset
    }

    private let store = FakeSettingsStore()

    /// A layout view model loaded from non-default stored sizes. The store is emptied afterwards (the view model
    /// reads it only in `init`), so `hasValue(for:)` later reveals any write made by the split views.
    private func makeLayout() -> WorkspaceLayoutViewModel {
        store.set(storedSidebarWidth, for: AppSettings.sidebarWidth)
        store.set(storedBottomHeight, for: AppSettings.bottomPanelHeight)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        store.removeAll()
        return layout
    }

    private func makeWindow(with content: NSView) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentView = content
        window.layoutIfNeeded()
        content.layoutSubtreeIfNeeded()
        return window
    }

    private func expectStoredSizes(_ coordinator: WorkspaceSplitCoordinator, layout: WorkspaceLayoutViewModel) {
        #expect(layout.sidebarWidth == storedSidebarWidth)
        #expect(layout.bottomPanelHeight == storedBottomHeight)
        #expect(abs(coordinator.sidebarPane.frame.width - CGFloat(layout.sidebarWidth)) <= tolerance)
        #expect(abs(coordinator.bottomPane.frame.height - CGFloat(layout.bottomPanelHeight)) <= tolerance)
    }

    private func expectNoStoreWrites(_ layout: WorkspaceLayoutViewModel) async {
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
        #expect(!store.hasValue(for: AppSettings.bottomPanelHeight))
    }

    @Test func storedSizesAreAppliedWhenAttachedToWindowWithoutWritingToStore() async {
        let layout = makeLayout()
        let coordinator = WorkspaceSplitCoordinator(layout: layout)
        let window = makeWindow(with: coordinator.makeSplitView())
        defer { window.close() }
        expectStoredSizes(coordinator, layout: layout)
        await expectNoStoreWrites(layout)
    }

    @Test func windowResizeKeepsSidebarAndBottomSizes() async {
        let layout = makeLayout()
        let coordinator = WorkspaceSplitCoordinator(layout: layout)
        let splitView = coordinator.makeSplitView()
        let window = makeWindow(with: splitView)
        defer { window.close() }
        let grownSize = NSSize(
            width: Layout.windowDefaultWidth + windowGrowth,
            height: Layout.windowDefaultHeight + windowGrowth
        )
        window.setContentSize(grownSize)
        splitView.layoutSubtreeIfNeeded()
        #expect(abs(window.contentLayoutRect.width - grownSize.width) <= tolerance)
        expectStoredSizes(coordinator, layout: layout)
        await expectNoStoreWrites(layout)
    }

    @Test func dividerMoveIsReportedAndSaved() async {
        let layout = makeLayout()
        let coordinator = WorkspaceSplitCoordinator(layout: layout)
        let splitView = coordinator.makeSplitView()
        let window = makeWindow(with: splitView)
        defer { window.close() }
        let movedWidth = storedSidebarWidth + storedOffset
        splitView.setPosition(CGFloat(movedWidth), ofDividerAt: 0)
        #expect(abs(layout.sidebarWidth - movedWidth) <= Double(tolerance))
        await layout.flushPendingSave()
        #expect(abs(store.value(for: AppSettings.sidebarWidth) - movedWidth) <= Double(tolerance))
        #expect(layout.bottomPanelHeight == storedBottomHeight)
    }
}
