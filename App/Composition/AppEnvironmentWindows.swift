/// The project windows, their switcher and router, Settings > General and the coordinator folder chooser
/// (`AppEnvironment+WindowAssembly`, `windowParts`).
@MainActor
struct AppEnvironmentWindows {
    let switcher: AppKitProjectWindowSwitcher
    let windows: ProjectWindowsModel
    let hubChooser: CoordinatorFolderChooser
    let general: GeneralSettingsViewModel
    let router: ProjectWindowRouter
}
