import CoreKit
import Observation

/// Settings > General: the file tree defaults new project windows start with (`fileTree.showHiddenFiles`,
/// `fileTree.respectGitignore`). Each window keeps its own toggles in its tree's View Options, and those also write
/// these defaults, so `refresh()` re-reads the store whenever the tab appears.
@MainActor
@Observable
final class GeneralSettingsViewModel {
    var showHiddenFiles: Bool {
        didSet { store.set(showHiddenFiles, for: AppSettings.showHiddenFiles) }
    }

    var respectGitignore: Bool {
        didSet { store.set(respectGitignore, for: AppSettings.respectGitignore) }
    }

    @ObservationIgnored private let store: any SettingsStore

    init(store: any SettingsStore) {
        self.store = store
        showHiddenFiles = store.value(for: AppSettings.showHiddenFiles)
        respectGitignore = store.value(for: AppSettings.respectGitignore)
    }

    /// Re-reads both defaults (a window's View Options may have changed them). A changed value is written back
    /// unchanged by its `didSet`, which is harmless.
    func refresh() {
        let hidden = store.value(for: AppSettings.showHiddenFiles)
        let gitignore = store.value(for: AppSettings.respectGitignore)
        if hidden != showHiddenFiles {
            showHiddenFiles = hidden
        }
        if gitignore != respectGitignore {
            respectGitignore = gitignore
        }
    }
}
