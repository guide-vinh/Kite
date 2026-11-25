import Foundation

/// Settings → General → AI agents, the coordinator folder row (step 52): the stored hub folder, shown with `~`, Choose…
/// (the folder picker) and Clear (the next Window → Coordinator uses the default hub, S53).
extension GeneralSettingsViewModel {
    /// The folder as the row shows it (`~/…`); `nil` while none is chosen.
    var coordinatorFolderDisplayPath: String? {
        coordinatorFolderPath.isEmpty ? nil : (coordinatorFolderPath as NSString).abbreviatingWithTildeInPath
    }

    /// Asks for the hub folder and stores it; cancelling keeps the current one. A project folder is turned down by the
    /// picker (`CoordinatorFolderChooser`) and never stored.
    func chooseCoordinatorFolder() async {
        guard let folder = await coordinatorFolderPicker.pickFolder() else {
            return
        }
        setCoordinatorFolder(folder.path(percentEncoded: false))
    }

    /// Forgets the hub folder.
    func clearCoordinatorFolder() {
        setCoordinatorFolder("")
    }

    private func setCoordinatorFolder(_ path: String) {
        coordinatorFolderPath = path
        store.set(path, for: AppSettings.aiCoordinatorFolder)
        onCoordinatorFolderChange?()
    }
}
