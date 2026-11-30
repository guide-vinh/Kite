import CoreKit
import FileSystemKit

/// The projects' own app icons in the rail, the project switcher and the recents (ADR 2026-11-30
/// project-rail-shows-the-project-icon).
extension AppEnvironment {
    /// One store for the app, over the local-disk provider, following Settings > General's switch (`general`).
    static func projectIconStore(store: any SettingsStore) -> ProjectIconStore {
        ProjectIconStore(
            provider: FileManagerProjectIconProvider(),
            isEnabled: store.value(for: AppSettings.projectRailShowsProjectIcons)
        )
    }

    /// Settings > General's Show project icons switch reaches the store at once.
    static func follow(_ general: GeneralSettingsViewModel, with icons: ProjectIconStore) {
        general.onShowsProjectIconsChange = { [weak icons] in
            icons?.setEnabled($0)
        }
    }
}
