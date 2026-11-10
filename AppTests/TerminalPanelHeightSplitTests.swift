import AppKit
@testable import Kite
import Testing

/// The terminal (bottom panel) can be taller than the old fixed 600 pt maximum (brief 42 B): in a tall window it is
/// dragged up until the main area is at `Layout.mainAreaMinHeight(at:)`, at every UI text size, and a stored height
/// taller than a short window shows clamped without being rewritten, then comes back when the window grows.
@MainActor
struct TerminalPanelHeightSplitTests {
    /// Allowed difference between a pane's size and the expected size (pixel rounding).
    private static let tolerance: CGFloat = 1
    /// The tall window of the brief's renders.
    private static let tallHeight: CGFloat = 1100
    /// The old fixed maximum, which the panel must now pass.
    private static let oldMaximum: CGFloat = 600
    /// A stored height between the old maximum and what the tall window allows.
    private static let storedTallHeight: Double = 900

    private let store = FakeSettingsStore()

    private func makeWindow(with content: NSView, height: CGFloat) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Layout.windowDefaultWidth, height: height),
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

    private func mainHeight(_ splitView: NSSplitView, _ coordinator: WorkspaceSplitCoordinator) -> CGFloat {
        splitView.bounds.height - splitView.dividerThickness - coordinator.bottomPane.frame.height
    }

    /// Dragging to a panel height above 600 pt sticks and is stored; dragging past the top stops with the main area
    /// at its minimum for that text size, and that height is stored.
    @Test(arguments: UITextSize.allCases)
    func panelGrowsPastTheOldMaximumUntilTheMainAreaMinimum(size: UITextSize) async {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        let coordinator = WorkspaceSplitCoordinator(layout: layout)
        coordinator.update(scale: size.scale)
        let splitView = coordinator.makeSplitView()
        let window = makeWindow(with: splitView, height: Self.tallHeight)
        defer { window.close() }
        let available = splitView.bounds.height - splitView.dividerThickness

        splitView.setPosition(available - CGFloat(Self.storedTallHeight), ofDividerAt: 0)
        #expect(abs(coordinator.bottomPane.frame.height - CGFloat(Self.storedTallHeight)) <= Self.tolerance)
        #expect(abs(layout.bottomPanelHeight - Self.storedTallHeight) <= Double(Self.tolerance))

        // A drag to the very top is constrained by the delegate, as AppKit's own drag loop does.
        let top = splitView.delegate?.splitView?(splitView, constrainMinCoordinate: 0, ofSubviewAt: 0) ?? 0
        splitView.setPosition(top, ofDividerAt: 0)
        let minimum = CGFloat(Layout.mainAreaMinHeight(at: size.scale))
        #expect(abs(top - minimum) <= Self.tolerance, "\(size): top \(top)")
        #expect(abs(mainHeight(splitView, coordinator) - minimum) <= Self.tolerance, "\(size)")
        #expect(coordinator.bottomPane.frame.height > Self.oldMaximum, "\(size)")
        await layout.flushPendingSave()
        let stored = store.value(for: AppSettings.bottomPanelHeight)
        #expect(abs(stored - Double(available - minimum)) <= Double(Self.tolerance), "\(size): stored \(stored)")
    }

    /// A stored 900 pt panel in a default (720 pt) window shows clamped (the main area at its minimum) and is not
    /// rewritten; growing the window to 1100 pt shows the 900 pt again.
    @Test func tallStoredHeightSurvivesAWindowTooShortToShowIt() async {
        store.set(Self.storedTallHeight, for: AppSettings.bottomPanelHeight)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        store.removeAll()
        let coordinator = WorkspaceSplitCoordinator(layout: layout)
        let splitView = coordinator.makeSplitView()
        let window = makeWindow(with: splitView, height: Layout.windowDefaultHeight)
        defer { window.close() }
        let minimum = CGFloat(Layout.mainAreaMinHeight(at: .medium))
        #expect(abs(mainHeight(splitView, coordinator) - minimum) <= Self.tolerance)
        #expect(coordinator.bottomPane.frame.height < CGFloat(Self.storedTallHeight))
        #expect(layout.bottomPanelHeight == Self.storedTallHeight)

        window.setContentSize(NSSize(width: Layout.windowDefaultWidth, height: Self.tallHeight))
        splitView.layoutSubtreeIfNeeded()
        #expect(abs(coordinator.bottomPane.frame.height - CGFloat(Self.storedTallHeight)) <= Self.tolerance)
        #expect(layout.bottomPanelHeight == Self.storedTallHeight)
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.bottomPanelHeight), "a clamp is never written")
    }
}
