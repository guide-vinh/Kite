import CoreKit
@testable import Kite
import Testing

/// Settings > General: the file tree defaults for new windows are read from and written to the store; a change made
/// from a window's View Options shows after `refresh()`.
@MainActor
struct GeneralSettingsViewModelTests {
    private let store = FakeSettingsStore()

    @Test func startsFromTheStoredDefaults() {
        #expect(GeneralSettingsViewModel(store: store).showHiddenFiles == false)
        #expect(GeneralSettingsViewModel(store: store).respectGitignore == true)
        store.set(true, for: AppSettings.showHiddenFiles)
        store.set(false, for: AppSettings.respectGitignore)
        let viewModel = GeneralSettingsViewModel(store: store)
        #expect(viewModel.showHiddenFiles == true)
        #expect(viewModel.respectGitignore == false)
    }

    @Test func eachToggleWritesItsKey() {
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.showHiddenFiles = true
        #expect(store.value(for: AppSettings.showHiddenFiles) == true)
        #expect(!store.hasValue(for: AppSettings.respectGitignore))
        viewModel.respectGitignore = false
        #expect(store.value(for: AppSettings.respectGitignore) == false)
    }

    @Test func refreshShowsAChangeMadeByAWindow() {
        let viewModel = GeneralSettingsViewModel(store: store)
        store.set(true, for: AppSettings.showHiddenFiles) // A window's View Options.
        #expect(viewModel.showHiddenFiles == false)
        viewModel.refresh()
        #expect(viewModel.showHiddenFiles == true)
        #expect(viewModel.respectGitignore == true)
    }

    /// A new window's tree starts from what Settings wrote.
    @Test func aNewWindowTreeStartsFromTheDefaults() {
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.showHiddenFiles = true
        viewModel.respectGitignore = false
        let tree = FileTreeViewModel(
            root: SnapshotProject.root,
            lister: FakeDirectoryLister(),
            store: store,
            errors: WorkspaceErrorReporter(),
            logger: WorkspaceFixture.logger
        )
        #expect(tree.showHiddenFiles == true)
        #expect(tree.respectGitignore == false)
    }
}
