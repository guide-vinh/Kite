import CoreKit
import Observation

/// Settings > General: the file tree defaults new project windows start with (`fileTree.showHiddenFiles`,
/// `fileTree.respectGitignore`) and whether a single click opens the editor's preview tab
/// (`editor.usesPreviewTab`, read by every window at each open). Each window keeps its own tree toggles in its View
/// Options, and those also write these defaults, so `refresh()` re-reads the store whenever the tab appears.
@MainActor
@Observable
final class GeneralSettingsViewModel {
    var showHiddenFiles: Bool {
        didSet { store.set(showHiddenFiles, for: AppSettings.showHiddenFiles) }
    }

    var respectGitignore: Bool {
        didSet { store.set(respectGitignore, for: AppSettings.respectGitignore) }
    }

    var usesPreviewTab: Bool {
        didSet { store.set(usesPreviewTab, for: AppSettings.editorUsesPreviewTab) }
    }

    @ObservationIgnored private let store: any SettingsStore

    init(store: any SettingsStore) {
        self.store = store
        showHiddenFiles = store.value(for: AppSettings.showHiddenFiles)
        respectGitignore = store.value(for: AppSettings.respectGitignore)
        usesPreviewTab = store.value(for: AppSettings.editorUsesPreviewTab)
    }

    /// Re-reads the defaults (a window's View Options may have changed the tree's). A changed value is written back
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
        let previewTab = store.value(for: AppSettings.editorUsesPreviewTab)
        if previewTab != usesPreviewTab {
            usesPreviewTab = previewTab
        }
    }
}
