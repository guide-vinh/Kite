import AppKit
@testable import Kite
import Testing

/// The Terminal tool window hides the `main / bottom` split view's bottom pane: no divider, the main area takes the
/// full height, nothing is stored meanwhile (no window resize or layout pass writes a size), focus inside the hidden
/// pane goes back to the window, and showing it again restores the stored height.
@MainActor
struct WorkspaceSplitCoordinatorVisibilityTests {
    /// Allowed difference between a pane's size and the expected one (pixel rounding).
    private let tolerance: CGFloat = 1
    /// Offset from the default height, so the test cannot pass by accident with the default.
    private let storedOffset: Double = 60
    private let windowGrowth: CGFloat = 120
    private let store = FakeSettingsStore()

    private var storedBottomHeight: Double {
        Layout.bottomPanelDefaultHeight + storedOffset
    }

    private func makeSplit() -> (WorkspaceSplitCoordinator, NSSplitView, NSWindow, WorkspaceLayoutViewModel) {
        store.set(storedBottomHeight, for: AppSettings.bottomPanelHeight)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        store.removeAll()
        let coordinator = WorkspaceSplitCoordinator(layout: layout)
        let splitView = coordinator.makeSplitView()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight),
            styleMask: [.titled, .resizable], backing: .buffered, defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentView = splitView
        window.layoutIfNeeded()
        splitView.layoutSubtreeIfNeeded()
        return (coordinator, splitView, window, layout)
    }

    private func mainPane(of splitView: NSSplitView) throws -> NSView {
        try #require(splitView.arrangedSubviews.first)
    }

    @Test func hiddenBottomPaneLeavesTheFullHeightToTheMainArea() async throws {
        let (coordinator, splitView, window, layout) = makeSplit()
        defer { window.close() }
        coordinator.setBottomVisible(false)
        splitView.layoutSubtreeIfNeeded()
        #expect(coordinator.bottomPane.isHidden)
        let main = try mainPane(of: splitView)
        #expect(abs(main.frame.height - splitView.bounds.height) <= tolerance, "no divider, no panel")
        #expect(abs(main.frame.width - splitView.bounds.width) <= tolerance)

        window.setContentSize(NSSize(
            width: Layout.windowDefaultWidth + windowGrowth, height: Layout.windowDefaultHeight + windowGrowth
        ))
        splitView.layoutSubtreeIfNeeded()
        #expect(abs(main.frame.height - splitView.bounds.height) <= tolerance)
        #expect(layout.bottomPanelHeight == storedBottomHeight)
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.bottomPanelHeight), "hiding never stores a height")
    }

    @Test func showingTheBottomPaneAgainRestoresTheStoredHeight() async {
        let (coordinator, splitView, window, layout) = makeSplit()
        defer { window.close() }
        coordinator.setBottomVisible(false)
        splitView.layoutSubtreeIfNeeded()
        coordinator.setBottomVisible(true)
        splitView.layoutSubtreeIfNeeded()
        #expect(!coordinator.bottomPane.isHidden)
        #expect(abs(coordinator.bottomPane.frame.height - CGFloat(storedBottomHeight)) <= tolerance)
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.bottomPanelHeight))
    }

    /// Focus inside the bottom pane (the terminal) is given back to the window when it hides, so typing never goes
    /// to a hidden terminal; focus elsewhere is left alone.
    @Test func hidingTheBottomPaneTakesFocusOutOfIt() throws {
        let (coordinator, _, window, _) = makeSplit()
        defer { window.close() }
        let inside = FocusableView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        coordinator.bottomPane.addSubview(inside)
        #expect(window.makeFirstResponder(inside))
        coordinator.setBottomVisible(false)
        #expect(window.firstResponder !== inside)

        coordinator.setBottomVisible(true)
        let outside = FocusableView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        try mainPane(of: #require(window.contentView as? NSSplitView)).addSubview(outside)
        #expect(window.makeFirstResponder(outside))
        coordinator.setBottomVisible(false)
        #expect(window.firstResponder === outside)
    }

    /// A pane hidden before the first layout pass (the Terminal hidden when the window opens) gets the stored height
    /// once it is shown.
    @Test func paneHiddenAtOpenGetsTheStoredHeightWhenShown() {
        store.set(storedBottomHeight, for: AppSettings.bottomPanelHeight)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        let coordinator = WorkspaceSplitCoordinator(layout: layout)
        let splitView = coordinator.makeSplitView()
        coordinator.setBottomVisible(false)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight),
            styleMask: [.titled, .resizable], backing: .buffered, defer: true
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = splitView
        window.layoutIfNeeded()
        splitView.layoutSubtreeIfNeeded()
        coordinator.setBottomVisible(true)
        splitView.layoutSubtreeIfNeeded()
        #expect(abs(coordinator.bottomPane.frame.height - CGFloat(storedBottomHeight)) <= tolerance)
    }
}
