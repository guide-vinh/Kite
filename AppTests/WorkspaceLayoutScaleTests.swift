import Foundation
@testable import Kite
import Testing

/// The default sidebar width follows the UI text size (brief 30 B, G1): the scaled default never reaches the store,
/// a stored width other than 260 stays the user's at every size, a drag wins, and a drag back to exactly 260 returns
/// to following the scale.
@MainActor
struct WorkspaceLayoutScaleTests {
    private let store = FakeSettingsStore()

    private func layout(stored: Double? = nil) -> WorkspaceLayoutViewModel {
        if let stored {
            store.set(stored, for: AppSettings.sidebarWidth)
        }
        return WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
    }

    private static let widths: [(UITextSize, Double, Double)] = [
        (.small, 234, 220), (.medium, 260, 220), (.large, 299, 253), (.extraLarge, 338, 286),
    ]

    @Test func layoutFollowsTheScaleWithNothingStored() {
        let layout = layout()
        for (size, width, minimum) in Self.widths {
            layout.update(scale: size.scale)
            #expect(layout.sidebarWidth == width, "\(size)")
            #expect(layout.sidebarMinimumWidth == minimum, "\(size)")
            #expect(Layout.sidebarDefaultWidth(at: size.scale) == width, "\(size)")
            #expect(Layout.sidebarMinimumWidth(at: size.scale) == minimum, "\(size)")
        }
    }

    @Test func aDefaultNeverReachesTheStore() {
        let layout = layout()
        layout.update(scale: UITextSize.extraLarge.scale)
        layout.saveNow()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
        #expect(store.hasValue(for: AppSettings.bottomPanelHeight))
    }

    @Test func aBottomPanelDragDoesNotWriteTheSidebar() async {
        let layout = layout()
        layout.update(scale: UITextSize.large.scale)
        layout.updateBottomPanelHeight(Layout.bottomPanelMinHeight + 40)
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
        #expect(store.value(for: AppSettings.bottomPanelHeight) == Layout.bottomPanelMinHeight + 40)
    }

    /// The old behaviour wrote exactly 260 without the user choosing it: a stored 260 follows and is not rewritten.
    @Test func aStored260FollowsAndStaysInTheStore() {
        let layout = layout(stored: Layout.sidebarDefaultWidth)
        layout.update(scale: UITextSize.extraLarge.scale)
        #expect(layout.sidebarWidth == 338)
        layout.saveNow()
        #expect(store.value(for: AppSettings.sidebarWidth) == Layout.sidebarDefaultWidth)
    }

    /// A stored 261 is the user's width: it shows clamped to the scaled minimum and never changes in the store.
    @Test func aStoredWidthIsNeverRewritten() {
        let stored = Layout.sidebarDefaultWidth + 1
        let layout = layout(stored: stored)
        layout.update(scale: UITextSize.large.scale)
        #expect(layout.sidebarWidth == stored)
        layout.update(scale: UITextSize.extraLarge.scale)
        #expect(layout.sidebarWidth == 286)
        layout.saveNow()
        #expect(store.value(for: AppSettings.sidebarWidth) == stored)
        layout.update(scale: .medium)
        #expect(layout.sidebarWidth == stored)
    }

    @Test func aStoredWidthUnderTheScaledMinimumShowsClamped() {
        let layout = layout(stored: Layout.sidebarMinWidth)
        layout.update(scale: UITextSize.extraLarge.scale)
        #expect(layout.sidebarWidth == 286)
        layout.saveNow()
        #expect(store.value(for: AppSettings.sidebarWidth) == Layout.sidebarMinWidth)
    }

    /// A drag at any size is stored and wins at every size, also one that lands on the scaled default.
    @Test func aDragWinsAtEverySize() async {
        let layout = layout()
        layout.update(scale: UITextSize.large.scale)
        layout.updateSidebarWidth(305)
        layout.updateSidebarWidth(299) // Back onto Large's scaled default: still a drag.
        await layout.flushPendingSave()
        #expect(store.value(for: AppSettings.sidebarWidth) == 299)
        layout.update(scale: .medium)
        #expect(layout.sidebarWidth == 299)
        layout.update(scale: UITextSize.extraLarge.scale)
        #expect(layout.sidebarWidth == 299)
    }

    /// A drag back to exactly 260 is the one case that returns to following the scale.
    @Test func aDragBackTo260FollowsAgain() async {
        let layout = layout(stored: Layout.sidebarDefaultWidth + 30)
        layout.updateSidebarWidth(Layout.sidebarDefaultWidth)
        await layout.flushPendingSave()
        #expect(store.value(for: AppSettings.sidebarWidth) == Layout.sidebarDefaultWidth)
        layout.update(scale: UITextSize.extraLarge.scale)
        #expect(layout.sidebarWidth == 338)
    }

    /// Layout passes at a non-Medium scale are not drags: the current width, and widths under the scaled minimum.
    @Test func layoutPassesAreNotDrags() async {
        let layout = layout()
        layout.update(scale: UITextSize.extraLarge.scale)
        layout.sidebarDidResize(to: 338)
        layout.sidebarDidResize(to: 250)
        await layout.flushPendingSave()
        #expect(layout.sidebarWidth == 338)
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
    }

    @Test func dragsAreClampedToTheScaledMinimum() {
        let layout = layout()
        layout.update(scale: UITextSize.extraLarge.scale)
        layout.updateSidebarWidth(230)
        #expect(layout.sidebarWidth == 286)
        layout.update(scale: UITextSize.small.scale)
        layout.updateSidebarWidth(200)
        #expect(layout.sidebarWidth == 220)
    }

    @Test func aScaleChangeReportsWhetherTheWidthMoved() {
        let following = layout()
        #expect(following.update(scale: UITextSize.large.scale))
        #expect(!following.update(scale: UITextSize.large.scale), "the same scale does nothing")
        let chosen = layout(stored: Layout.sidebarDefaultWidth + 80)
        #expect(!chosen.update(scale: UITextSize.large.scale), "a user's width does not move")
    }
}
