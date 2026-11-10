import CoreKit
import Foundation
import os

/// The composition root's project builders: the picker (recents, launch restore), the project windows model and
/// the app name; and the open path for folders that come from the system (the Dock icon, `open -a`).
extension AppEnvironment {
    static func projectPicker(
        store: any SettingsStore,
        appName: String,
        recentBranches: RecentBranchesViewModel,
        restoresOpenProjects: Bool,
        logger: Logger,
        settingsErrors: SettingsErrorCenter
    ) -> ProjectPickerViewModel {
        ProjectPickerViewModel(
            store: store,
            picker: OpenPanelFolderPicker(),
            validator: FileManagerFolderValidator(),
            appName: appName,
            logger: logger,
            restoresOpenProjects: restoresOpenProjects,
            settingsErrors: settingsErrors,
            version: AppVersion(bundle: .main),
            recentBranches: recentBranches
        )
    }

    /// The project windows (persisted in `store`), restored at launch from the picker's validated records; their
    /// projects follow the rail's order.
    static func projectWindows(
        store: any SettingsStore, logger: Logger, picker: ProjectPickerViewModel, registry: WorkspaceRegistry
    ) -> ProjectWindowsModel {
        let windows = ProjectWindowsModel(store: store, logger: logger) {
            await picker.windowsToRestore()
        }
        registry.onOrderChange = { [weak windows] order in
            windows?.reorder(by: order)
        }
        return windows
    }

    /// Folders dropped on the Dock icon or passed to `open -a` (`KiteAppDelegate`), after the launch restore
    /// (`SystemFolderOpener`).
    func openFolders(_ urls: [URL]) async {
        await SystemFolderOpener(
            windows: projectWindows, picker: projectPicker, workspaces: workspaces, router: projectWindowRouter
        ).open(urls)
    }

    /// The user-visible app name from the bundle (display name, then bundle name, then process name).
    static func appName(from bundle: Bundle) -> String {
        let keys = ["CFBundleDisplayName", kCFBundleNameKey as String]
        for key in keys {
            if let name = bundle.object(forInfoDictionaryKey: key) as? String, !name.isEmpty {
                return name
            }
        }
        return ProcessInfo.processInfo.processName
    }
}
