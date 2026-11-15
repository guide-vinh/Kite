import AppKit
@testable import Kite
import Testing

/// Kite's own `sidebar | main area` split view (Floating Glass piece E1, `WorkspaceColumnsCoordinator`): the stored
/// width opens it and is never overwritten by a clamp, a width that does not fit the window is applied once the window
/// has widened (the step-25 retry), a hidden sidebar stays hidden through resizes and opens at the stored width (the
/// step-25 held request), the divider is invisible with its hit area in the gutter below the window-drag band, and a
/// real mouse drag in the gutter resizes the sidebar and is stored.
@MainActor
struct WorkspaceColumnsCoordinatorTests {
    /// Allowed difference between a pane's size and the expected one (pixel rounding).
    private let tolerance: CGFloat = 1
    /// Offset from the default width, so the test cannot pass by accident with the default.
    private let storedOffset: Double = 60
    /// How far the real mouse drag moves the divider.
    private let dragDistance: CGFloat = 50
    /// The title-bar row height given to the coordinator (the top band of the gutter drags the window).
    private let titleRowHeight: CGFloat = 40
    private let store = FakeSettingsStore()

    private var storedWidth: Double {
        Layout.sidebarDefaultWidth + storedOffset
    }

    /// A window narrower than the stored sidebar plus the main area's terminal width, but wide enough for the sidebar's
    /// minimum.
    private var narrowWidth: CGFloat {
        CGFloat(Layout.sidebarMinWidth + Layout.mainAreaTerminalWidth + storedOffset / 2)
    }

    @MainActor private struct Harness {
        let coordinator: WorkspaceColumnsCoordinator
        let split: NSSplitView
        let window: NSWindow
        let layout: WorkspaceLayoutViewModel

        var sidebar: NSView {
            coordinator.sidebarPane
        }

        func resize(width: CGFloat) {
            window.setContentSize(NSSize(width: width, height: Layout.windowDefaultHeight))
            split.layoutSubtreeIfNeeded()
        }
    }

    /// The split view in a real (unshown) window, from a stored sidebar width; the store is emptied afterwards (the
    /// view model reads it only in `init`), so `hasValue(for:)` later reveals any write made by the split view.
    private func makeHarness(width: CGFloat = Layout.windowDefaultWidth) -> Harness {
        store.set(storedWidth, for: AppSettings.sidebarWidth)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        store.removeAll()
        let coordinator = WorkspaceColumnsCoordinator(layout: layout)
        coordinator.update(titleRowHeight: titleRowHeight)
        let split = coordinator.makeSplitView()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: Layout.windowDefaultHeight),
            styleMask: [.titled, .resizable], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = split
        window.layoutIfNeeded()
        split.layoutSubtreeIfNeeded()
        return Harness(coordinator: coordinator, split: split, window: window, layout: layout)
    }

    private func expectNoStoreWrites(_ layout: WorkspaceLayoutViewModel) async {
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
    }

    private func isClose(_ value: CGFloat, _ expected: Double) -> Bool {
        abs(value - CGFloat(expected)) <= tolerance
    }

    @Test func drawsNoDividerAndOpensAtTheStoredWidth() async {
        let harness = makeHarness()
        defer { harness.window.close() }
        #expect(harness.split.dividerThickness == 0)
        #expect(harness.split.dividerColor == .clear)
        #expect(harness.split.subviews.count == harness.split.arrangedSubviews.count, "no divider subview")
        #expect(isClose(harness.sidebar.frame.width, storedWidth))
        #expect(harness.layout.sidebarWidth == storedWidth)
        await expectNoStoreWrites(harness.layout)
    }

    /// The step-25 retry: a stored width that does not fit the window is clamped (the main area keeps its terminal
    /// width, UX2-01),
    /// not stored, and applied once the window has widened.
    @Test func aWidthThatDoesNotFitIsAppliedOnceTheWindowWidens() async {
        let harness = makeHarness(width: narrowWidth)
        defer { harness.window.close() }
        let room = Double(harness.split.bounds.width) - Layout.mainAreaTerminalWidth
        #expect(isClose(harness.sidebar.frame.width, room), "clamped: \(harness.sidebar.frame.width)")
        harness.resize(width: Layout.windowDefaultWidth)
        #expect(isClose(harness.sidebar.frame.width, storedWidth), "widened: \(harness.sidebar.frame.width)")
        harness.resize(width: narrowWidth)
        #expect(isClose(harness.sidebar.frame.width, room), "narrowed again: \(harness.sidebar.frame.width)")
        #expect(harness.layout.sidebarWidth == storedWidth)
        await expectNoStoreWrites(harness.layout)
    }

    /// The step-25 held request: while hidden the sidebar takes no space and no resize opens it or stores a width; a
    /// width stored meanwhile is the one it opens at.
    @Test func aHiddenSidebarStaysHiddenAndOpensAtTheStoredWidth() async {
        let harness = makeHarness()
        defer { harness.window.close() }
        harness.coordinator.setSidebarVisible(false)
        harness.split.layoutSubtreeIfNeeded()
        #expect(harness.split.isSubviewCollapsed(harness.sidebar))
        let main = harness.split.arrangedSubviews[1]
        #expect(isClose(main.frame.width, Double(harness.split.bounds.width)), "no sidebar, no divider")
        harness.resize(width: Layout.windowDefaultWidth + CGFloat(storedOffset))
        harness.resize(width: narrowWidth)
        #expect(harness.split.isSubviewCollapsed(harness.sidebar), "a resize opened the hidden sidebar")
        await expectNoStoreWrites(harness.layout)
        let wanted = Layout.sidebarDefaultWidth
        harness.layout.updateSidebarWidth(wanted)
        harness.resize(width: Layout.windowDefaultWidth)
        harness.coordinator.setSidebarVisible(true)
        harness.split.layoutSubtreeIfNeeded()
        #expect(!harness.split.isSubviewCollapsed(harness.sidebar))
        #expect(isClose(harness.sidebar.frame.width, wanted), "shown: \(harness.sidebar.frame.width)")
    }

    /// The divider's hit area is the gutter after the sidebar, below the window-drag band at the top.
    @Test func theDividerHitAreaIsTheGutterBelowTheDragBand() {
        let harness = makeHarness()
        defer { harness.window.close() }
        let edge = harness.sidebar.frame.maxX
        let split = harness.split
        let middle = split.bounds.midY
        for x in [edge, edge + Layout.panelGutter / 2, edge + Layout.panelGutter - tolerance] {
            let point = split.convert(NSPoint(x: x, y: middle), to: nil)
            #expect(harness.window.contentView?.hitTest(point) === split, "x \(x)")
        }
        let past = split.convert(NSPoint(x: edge + Layout.panelGutter + tolerance, y: middle), to: nil)
        #expect(harness.window.contentView?.hitTest(past) !== split, "past the gutter")
        let bandY = split.isFlipped ? titleRowHeight / 2 : split.bounds.height - titleRowHeight / 2
        let band = split.convert(NSPoint(x: edge + Layout.panelGutter / 2, y: bandY), to: nil)
        #expect(harness.window.contentView?.hitTest(band) !== split, "the drag band is not the divider")
    }

    /// A real `mouseDown` / `mouseDragged` / `mouseUp` in the gutter runs `NSSplitView`'s own tracking loop: the
    /// events after the press are queued first, so the loop reads them.
    @Test func aRealMouseDragInTheGutterResizesTheSidebarAndIsStored() async throws {
        let harness = makeHarness()
        defer { harness.window.close() }
        let start = harness.sidebar.frame.width
        let split = harness.split
        let y = split.bounds.midY
        let from = split.convert(NSPoint(x: start + Layout.panelGutter / 2, y: y), to: nil)
        let to = NSPoint(x: from.x + dragDistance, y: from.y)
        let down = try mouseEvent(.leftMouseDown, at: from, in: harness.window)
        for (type, point) in [(NSEvent.EventType.leftMouseDragged, to), (.leftMouseUp, to)] {
            try NSApp.postEvent(mouseEvent(type, at: point, in: harness.window), atStart: false)
        }
        split.mouseDown(with: down)
        let wanted = Double(start + dragDistance)
        #expect(isClose(harness.sidebar.frame.width, wanted), "after the drag: \(harness.sidebar.frame.width)")
        #expect(abs(harness.layout.sidebarWidth - wanted) <= Double(tolerance))
        await harness.layout.flushPendingSave()
        #expect(abs(store.value(for: AppSettings.sidebarWidth) - wanted) <= Double(tolerance))
    }

    private func mouseEvent(_ type: NSEvent.EventType, at point: NSPoint, in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }
}
