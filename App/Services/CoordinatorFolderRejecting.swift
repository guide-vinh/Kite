import Foundation

/// Tells the user a folder chosen as the coordinator's hub is a project (`CoordinatorHubFolderState.projectNotHub`).
@MainActor
protocol CoordinatorFolderRejecting {
    /// `true` when the user wants to choose another folder; `false`: cancel.
    func chooseAnotherFolder(instead folder: URL) async -> Bool
}
