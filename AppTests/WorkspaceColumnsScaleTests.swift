import AppKit
@testable import Kite
import Testing

/// The sidebar split view at non-Medium text sizes (brief 30 B traps 4 to 6, G1): opening at a scale with nothing
/// stored shows the scaled default and writes nothing, a live change moves a following sidebar only, and a window too
/// narrow for it clamps through the range without being stored.
@MainActor
struct WorkspaceColumnsScaleTests {
    private let tolerance: CGFloat = 1
    private let store = FakeSettingsStore()

    @MainActor private struct Harness {
        let coordinator: WorkspaceColumnsCoordinator
        let split: NSSplitView
        let window: NSWindow
        let layout: WorkspaceLayoutViewModel

        var sidebarWidth: CGFloat {
            coordinator.sidebarPane.frame.width
        }
    }

    private func makeHarness(
        stored: Double? = nil, scale: UIScale, width: CGFloat = Layout.windowDefaultWidth
    ) -> Harness {
        if let stored {
            store.set(stored, for: AppSettings.sidebarWidth)
        }
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        let coordinator = WorkspaceColumnsCoordinator(layout: layout)
        let split = coordinator.makeSplitView()
        coordinator.update(scale: scale) // As `WorkspaceColumnsView` does, before the first layout.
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

    private func isClose(_ value: CGFloat, _ expected: Double) -> Bool {
        abs(value - CGFloat(expected)) <= tolerance
    }

    /// Trap 4: opening at Extra Large with nothing stored, then closing, writes no sidebar key.
    @Test func openingAtExtraLargeDoesNotStoreTheDefault() {
        let harness = makeHarness(scale: UITextSize.extraLarge.scale)
        defer { harness.window.close() }
        #expect(isClose(harness.sidebarWidth, 338), "\(harness.sidebarWidth)")
        harness.layout.saveNow()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
    }

    /// Trap 5: a live text size change moves a following sidebar, and is not reported as a drag.
    @Test func aLiveChangeMovesAFollowingSidebar() async {
        let harness = makeHarness(scale: .medium)
        defer { harness.window.close() }
        #expect(isClose(harness.sidebarWidth, 260), "\(harness.sidebarWidth)")
        harness.coordinator.update(scale: UITextSize.extraLarge.scale)
        harness.split.layoutSubtreeIfNeeded()
        #expect(isClose(harness.sidebarWidth, 338), "\(harness.sidebarWidth)")
        harness.coordinator.update(scale: UITextSize.small.scale)
        harness.split.layoutSubtreeIfNeeded()
        #expect(isClose(harness.sidebarWidth, 234), "\(harness.sidebarWidth)")
        await harness.layout.flushPendingSave()
        harness.layout.saveNow()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
    }

    /// Trap 5, the other half: a user's stored width stays put when the size changes.
    @Test func aLiveChangeLeavesAUsersWidth() async {
        let stored = Layout.sidebarDefaultWidth + 70
        let harness = makeHarness(stored: stored, scale: .medium)
        defer { harness.window.close() }
        harness.coordinator.update(scale: UITextSize.large.scale)
        harness.split.layoutSubtreeIfNeeded()
        #expect(isClose(harness.sidebarWidth, stored), "\(harness.sidebarWidth)")
        await harness.layout.flushPendingSave()
        harness.layout.saveNow()
        #expect(store.value(for: AppSettings.sidebarWidth) == stored)
    }

    /// Trap 6: a window too narrow for the scaled default clamps through `widthRange`, and the clamp is not stored.
    @Test func aNarrowWindowClampsWithoutStoring() {
        let extraLarge = UITextSize.extraLarge.scale
        let width = CGFloat(Layout.sidebarMinimumWidth(at: extraLarge) + Layout.mainAreaTerminalWidth) + 20
        let harness = makeHarness(scale: extraLarge, width: width)
        defer { harness.window.close() }
        #expect(harness.sidebarWidth < 338, "\(harness.sidebarWidth)")
        #expect(harness.sidebarWidth >= CGFloat(Layout.sidebarMinimumWidth(at: extraLarge)) - tolerance)
        harness.layout.saveNow()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
        harness.window.setContentSize(NSSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight))
        harness.split.layoutSubtreeIfNeeded()
        #expect(isClose(harness.sidebarWidth, 338), "the default comes back with the room")
    }
}
