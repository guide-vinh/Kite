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

    /// UX2-38: with Restore terminal tabs off, Restore terminal output shows off (nothing is restored), and the stored
    /// choice is kept for when tabs are restored again; the switch writes the stored choice.
    @Test func restoredOutputShowsOffWhileTabsAreNotRestored() {
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.restoresTerminalTabs = true
        viewModel.restoresTerminalOutput = true
        #expect(viewModel.showsTerminalOutputRestored)
        viewModel.restoresTerminalTabs = false
        #expect(!viewModel.showsTerminalOutputRestored)
        #expect(store.value(for: AppSettings.terminalRestoresScrollback) == true)
        viewModel.restoresTerminalTabs = true
        #expect(viewModel.showsTerminalOutputRestored)
        viewModel.showsTerminalOutputRestored = false
        #expect(store.value(for: AppSettings.terminalRestoresScrollback) == false)
    }

    @Test func refreshShowsAChangeMadeByAWindow() {
        let viewModel = GeneralSettingsViewModel(store: store)
        store.set(true, for: AppSettings.showHiddenFiles) // A window's View Options.
        #expect(viewModel.showHiddenFiles == false)
        viewModel.refresh()
        #expect(viewModel.showHiddenFiles == true)
        #expect(viewModel.respectGitignore == true)
    }

    @Test func previewTabToggleReadsAndWritesItsKey() {
        #expect(GeneralSettingsViewModel(store: store).usesPreviewTab == false)
        store.set(true, for: AppSettings.editorUsesPreviewTab)
        let viewModel = GeneralSettingsViewModel(store: store)
        #expect(viewModel.usesPreviewTab == true)
        viewModel.usesPreviewTab = false
        #expect(store.value(for: AppSettings.editorUsesPreviewTab) == false)
        #expect(!store.hasValue(for: AppSettings.showHiddenFiles))
    }

    @Test func refreshShowsAChangedPreviewTabValue() {
        let viewModel = GeneralSettingsViewModel(store: store)
        store.set(true, for: AppSettings.editorUsesPreviewTab)
        viewModel.refresh()
        #expect(viewModel.usesPreviewTab == true)
    }

    /// The toggle reaches a window's next single click without reopening it.
    @Test func toggleChangesTheNextOpenOfAnOpenWindow() async {
        let fixture = EditorTabsFixture(store: store)
        let viewModel = GeneralSettingsViewModel(store: store)
        await fixture.select(["a.swift"])
        viewModel.usesPreviewTab = true
        await fixture.select(["b.swift"])
        #expect(fixture.tabs.tabs.map(\.isPreview) == [false, true])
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
