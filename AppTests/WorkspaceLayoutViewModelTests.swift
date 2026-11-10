import Foundation
@testable import Kite
import Testing

@MainActor
struct WorkspaceLayoutViewModelTests {
    private let store = FakeSettingsStore()
    /// Taller than the old fixed 600 pt maximum.
    private static let tallPanelHeight: Double = 900

    @Test func defaultsWhenNothingStored() {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        #expect(layout.sidebarWidth == Layout.sidebarDefaultWidth)
        #expect(layout.bottomPanelHeight == Layout.bottomPanelDefaultHeight)
    }

    @Test func initialSizesReadFromStore() {
        store.set(Layout.sidebarMinWidth + 10, for: AppSettings.sidebarWidth)
        store.set(Layout.bottomPanelMinHeight + 20, for: AppSettings.bottomPanelHeight)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        #expect(layout.sidebarWidth == Layout.sidebarMinWidth + 10)
        #expect(layout.bottomPanelHeight == Layout.bottomPanelMinHeight + 20)
    }

    @Test func outOfRangeStoredValuesAreClamped() {
        store.set(Layout.sidebarMaxWidth * 10, for: AppSettings.sidebarWidth)
        store.set(-5, for: AppSettings.bottomPanelHeight)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        #expect(layout.sidebarWidth == Layout.sidebarMaxWidth)
        #expect(layout.bottomPanelHeight == Layout.bottomPanelMinHeight)
    }

    /// A stored height above the old 600 pt cap is kept as it is (shown clamped by the split view only); a non-finite
    /// one is not a height and gives the default (set through an update: the fake store's JSON cannot hold it).
    @Test func tallAndNonFiniteHeights() {
        store.set(Self.tallPanelHeight, for: AppSettings.bottomPanelHeight)
        #expect(WorkspaceLayoutViewModel(store: store, saveDebounce: .zero).bottomPanelHeight == Self.tallPanelHeight)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .seconds(3600))
        for height in [Double.infinity, .nan] {
            layout.updateBottomPanelHeight(height)
            #expect(layout.bottomPanelHeight == Layout.bottomPanelDefaultHeight, "\(height)")
        }
        layout.saveNow()
    }

    @Test func updateThenFlushPersists() async {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        layout.updateSidebarWidth(Layout.sidebarMinWidth + 1)
        layout.updateBottomPanelHeight(Layout.bottomPanelMinHeight + 2)
        await layout.flushPendingSave()
        #expect(store.value(for: AppSettings.sidebarWidth) == Layout.sidebarMinWidth + 1)
        #expect(store.value(for: AppSettings.bottomPanelHeight) == Layout.bottomPanelMinHeight + 2)
    }

    @Test func updateIsNotSavedBeforeDebounceElapses() {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .seconds(3600))
        layout.updateSidebarWidth(Layout.sidebarMinWidth + 1)
        #expect(layout.sidebarWidth == Layout.sidebarMinWidth + 1)
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
        layout.saveNow()
    }

    @Test func saveNowPersistsImmediately() {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .seconds(3600))
        layout.updateSidebarWidth(Layout.sidebarMinWidth + 3)
        layout.saveNow()
        #expect(store.value(for: AppSettings.sidebarWidth) == Layout.sidebarMinWidth + 3)
        #expect(store.value(for: AppSettings.bottomPanelHeight) == Layout.bottomPanelDefaultHeight)
    }

    /// The bottom panel has no fixed maximum (brief 42 B, the split view applies the window's bound); the sidebar
    /// keeps its own.
    @Test func updatesAreClampedToLayoutBounds() {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        layout.updateSidebarWidth(Layout.sidebarMinWidth - 50)
        layout.updateBottomPanelHeight(Self.tallPanelHeight)
        #expect(layout.sidebarWidth == Layout.sidebarMinWidth)
        #expect(layout.bottomPanelHeight == Self.tallPanelHeight)
        layout.updateSidebarWidth(Layout.sidebarMaxWidth + 50)
        layout.updateBottomPanelHeight(Layout.bottomPanelMinHeight - 50)
        #expect(layout.sidebarWidth == Layout.sidebarMaxWidth)
        #expect(layout.bottomPanelHeight == Layout.bottomPanelMinHeight)
    }

    @Test func sidebarResizeWithinRangeIsStored() async {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        let width = Layout.sidebarDefaultWidth + 40
        layout.sidebarDidResize(to: width)
        #expect(layout.sidebarWidth == width)
        await layout.flushPendingSave()
        #expect(store.value(for: AppSettings.sidebarWidth) == width)
    }

    @Test func sidebarResizeBelowThresholdIsIgnored() async {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        layout.sidebarDidResize(to: Layout.sidebarDefaultWidth + Layout.paneSizeChangeThreshold / 2)
        #expect(layout.sidebarWidth == Layout.sidebarDefaultWidth)
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
    }

    @Test func sidebarResizeOutsideAllowedRangeIsIgnored() async {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        for width in [0, Layout.sidebarMinWidth - 1, Layout.sidebarMaxWidth + 1] {
            layout.sidebarDidResize(to: width)
        }
        #expect(layout.sidebarWidth == Layout.sidebarDefaultWidth)
        await layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
    }

    @Test func sidebarResizeToTheBoundsIsStored() {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        layout.sidebarDidResize(to: Layout.sidebarMinWidth)
        #expect(layout.sidebarWidth == Layout.sidebarMinWidth)
        layout.sidebarDidResize(to: Layout.sidebarMaxWidth)
        #expect(layout.sidebarWidth == Layout.sidebarMaxWidth)
    }
}
