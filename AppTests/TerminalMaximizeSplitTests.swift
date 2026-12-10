import AppKit
@testable import Kite
import Testing

/// Maximize Terminal in the AppKit split views (brief 42 A items 1, 2, 7): the main pane hides and the bottom panel
/// takes the full height; no window resize, layout pass or stray divider move while maximized stores a panel height
/// or a sidebar width; restoring puts the divider back at the stored height; focus inside the hidden editor pane goes
/// back to the window; a double click on the divider calls the toggle, and only on the divider.
@MainActor
struct TerminalMaximizeSplitTests {
    /// Allowed difference between a pane's size and the expected one (pixel rounding).
    private let tolerance: CGFloat = 1
    /// Offset from the defaults, so the tests cannot pass by accident with them.
    private let storedOffset: Double = 60
    private let windowGrowth: CGFloat = 120
    private let titleRowHeight: CGFloat = 40
    /// Height of the split view's own strip above the maximized panel in the hit test.
    private let strip: CGFloat = 4
    private let store = FakeSettingsStore()

    private var storedBottomHeight: Double {
        Layout.bottomPanelDefaultHeight + storedOffset
    }

    private typealias Split = (WorkspaceSplitCoordinator, LayoutNotifyingSplitView, NSWindow, WorkspaceLayoutViewModel)

    /// Counts the divider's double clicks.
    @MainActor private final class Counter {
        var count = 0
    }

    private func makeSplit() throws -> Split {
        store.set(storedBottomHeight, for: AppSettings.bottomPanelHeight)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        store.removeAll()
        let coordinator = WorkspaceSplitCoordinator(layout: layout)
        coordinator.update(titleRowHeight: titleRowHeight)
        let splitView = coordinator.makeSplitView()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight),
            styleMask: [.titled, .resizable], backing: .buffered, defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentView = splitView
        window.layoutIfNeeded()
        splitView.layoutSubtreeIfNeeded()
        return try (coordinator, #require(splitView as? LayoutNotifyingSplitView), window, layout)
    }

    @Test func hidingTheMainPaneGivesTheTerminalTheFullHeightAndStoresNothing() async throws {
        let (coordinator, splitView, window, layout) = try makeSplit()
        defer { window.close() }
        coordinator.setMainVisible(false)
        splitView.layoutSubtreeIfNeeded()
        #expect(coordinator.mainPane.isHidden)
        let bottom = coordinator.bottomPane
        #expect(abs(bottom.frame.height - splitView.bounds.height) <= tolerance, "no divider, no editor")
        let panel = try #require(bottom as? FloatingPanelView)
        #expect(panel.insets.top == Layout.panelGutter, "a full gutter at the top")
        #expect(panel.dragBandHeight == titleRowHeight, "the gutter beside the header drags the window")

        window.setContentSize(NSSize(
            width: Layout.windowDefaultWidth + windowGrowth, height: Layout.windowDefaultHeight + windowGrowth
        ))
        splitView.layoutSubtreeIfNeeded()
        coordinator.update(scale: UIScale(factor: TextScale.extraLargeFactor)) // A text size change re-applies nothing.
        splitView.layoutSubtreeIfNeeded()
        #expect(abs(bottom.frame.height - splitView.bounds.height) <= tolerance)
        #expect(layout.bottomPanelHeight == storedBottomHeight)
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.bottomPanelHeight), "maximizing never stores a height")
    }

    @Test func showingTheMainPaneAgainRestoresTheStoredHeight() async throws {
        let (coordinator, splitView, window, layout) = try makeSplit()
        defer { window.close() }
        coordinator.setMainVisible(false)
        splitView.layoutSubtreeIfNeeded()
        coordinator.setMainVisible(true)
        splitView.layoutSubtreeIfNeeded()
        #expect(!coordinator.mainPane.isHidden)
        #expect(abs(coordinator.bottomPane.frame.height - CGFloat(storedBottomHeight)) <= tolerance)
        let panel = try #require(coordinator.bottomPane as? FloatingPanelView)
        #expect(panel.insets.top == Layout.panelGutter / 2)
        #expect(panel.dragBandHeight == 0)
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.bottomPanelHeight))
    }

    @Test func hidingTheMainPaneTakesFocusOutOfTheEditor() throws {
        let (coordinator, _, window, _) = try makeSplit()
        defer { window.close() }
        let inside = FocusableView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        coordinator.mainPane.addSubview(inside)
        #expect(window.makeFirstResponder(inside))
        coordinator.setMainVisible(false)
        #expect(window.firstResponder !== inside)
    }

    /// While maximized the sidebar is hidden too: resizes (the rail column leaving, the window growing) store no
    /// sidebar width, and the sidebar comes back at the stored width.
    @Test func noSidebarWidthIsStoredWhileMaximized() async {
        let storedWidth = Layout.sidebarDefaultWidth + storedOffset
        store.set(storedWidth, for: AppSettings.sidebarWidth)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        store.removeAll()
        let columns = WorkspaceColumnsCoordinator(layout: layout)
        let split = columns.makeSplitView()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight),
            styleMask: [.titled, .resizable], backing: .buffered, defer: true
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = split
        window.layoutIfNeeded()
        split.layoutSubtreeIfNeeded()
        columns.setSidebarVisible(false)
        columns.mainBottom.setMainVisible(false)
        window.setContentSize(NSSize(
            width: Layout.windowDefaultWidth + windowGrowth, height: Layout.windowDefaultHeight
        ))
        split.layoutSubtreeIfNeeded()
        split.setPosition(CGFloat(storedWidth + storedOffset), ofDividerAt: 0)
        split.layoutSubtreeIfNeeded()
        columns.mainBottom.setMainVisible(true)
        columns.setSidebarVisible(true)
        split.layoutSubtreeIfNeeded()
        #expect(abs(columns.sidebarPane.frame.width - CGFloat(storedWidth)) <= tolerance)
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
        #expect(!store.hasValue(for: AppSettings.bottomPanelHeight))
    }

    /// A double click in the gap between the panels calls the toggle; the divider's band is the gutter around it.
    @Test func aDoubleClickOnTheDividerCallsTheToggle() throws {
        let (coordinator, splitView, window, _) = try makeSplit()
        defer { window.close() }
        let toggles = Counter()
        coordinator.onDividerDoubleClick = { toggles.count += 1 }
        let main = coordinator.mainPane.frame
        let onDivider = NSPoint(x: splitView.bounds.midX, y: main.maxY + splitView.dividerThickness / 2)
        #expect(splitView.isOnDivider(onDivider))
        try splitView.mouseDown(with: mouseDown(at: onDivider, in: splitView, clickCount: 2))
        #expect(toggles.count == 1)

        let inEditor = NSPoint(x: splitView.bounds.midX, y: main.midY)
        let inTerminal = NSPoint(x: splitView.bounds.midX, y: coordinator.bottomPane.frame.midY)
        #expect(!splitView.isOnDivider(inEditor))
        #expect(!splitView.isOnDivider(inTerminal))
        let edge = NSPoint(x: onDivider.x, y: main.maxY - Layout.panelGutter / 2 + tolerance)
        #expect(splitView.isOnDivider(edge), "the gutter half of the editor's pane counts")

        coordinator.setMainVisible(false)
        splitView.layoutSubtreeIfNeeded()
        #expect(!splitView.isOnDivider(onDivider), "maximized: no divider")
    }

    /// Maximized, a hit that AppKit answers with the split view itself above the terminal panel (macOS 27.0.1 left a
    /// strip there, hosted 48559020880) goes to the panel's window-drag band; with both panes shown the divider keeps
    /// its hit. The strip is made here by moving the panel down, so the test does not depend on the macOS version.
    @Test func maximizedTheSplitViewsOwnStripAboveThePanelDragsTheWindow() throws {
        let (coordinator, splitView, window, _) = try makeSplit()
        defer { window.close() }
        let onDivider = NSPoint(
            x: splitView.bounds.midX, y: coordinator.mainPane.frame.maxY + splitView.dividerThickness / 2
        )
        #expect(splitView.hitTest(splitView.convert(onDivider, to: splitView.superview)) === splitView)

        coordinator.setMainVisible(false)
        splitView.layoutSubtreeIfNeeded()
        let bottom = coordinator.bottomPane
        bottom.frame.origin.y += strip
        let above = NSPoint(x: splitView.bounds.midX, y: bottom.frame.minY - strip / 2)
        let hit = splitView.hitTest(splitView.convert(above, to: splitView.superview))
        #expect(hit is WindowDragView, "hit: \(hit.map { String(describing: type(of: $0)) } ?? "none")")
    }

    /// A mouse-down at `point` (split view coordinates) in its window.
    private func mouseDown(at point: NSPoint, in view: NSView, clickCount: Int) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: .leftMouseDown, location: view.convert(point, to: nil), modifierFlags: [], timestamp: 0,
            windowNumber: view.window?.windowNumber ?? 0, context: nil, eventNumber: 0, clickCount: clickCount,
            pressure: 1
        ))
    }
}
