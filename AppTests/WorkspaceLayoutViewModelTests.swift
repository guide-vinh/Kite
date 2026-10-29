import Foundation
@testable import Kite
import Testing

@MainActor
struct WorkspaceLayoutViewModelTests {
    private let store = FakeSettingsStore()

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

    @Test func updatesAreClampedToLayoutBounds() {
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        layout.updateSidebarWidth(Layout.sidebarMinWidth - 50)
        layout.updateBottomPanelHeight(Layout.bottomPanelMaxHeight + 50)
        #expect(layout.sidebarWidth == Layout.sidebarMinWidth)
        #expect(layout.bottomPanelHeight == Layout.bottomPanelMaxHeight)
        layout.updateSidebarWidth(Layout.sidebarMaxWidth + 50)
        layout.updateBottomPanelHeight(Layout.bottomPanelMinHeight - 50)
        #expect(layout.sidebarWidth == Layout.sidebarMaxWidth)
        #expect(layout.bottomPanelHeight == Layout.bottomPanelMinHeight)
    }
}
