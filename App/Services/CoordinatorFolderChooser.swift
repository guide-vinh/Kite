import Foundation

/// Picks the coordinator's hub folder and turns down a project (step 52 follow-up): a folder that is
/// `.projectNotHub` is never returned; the user is told and may choose another (or cancel). Used by Window →
/// Coordinator (`CoordinatorLauncher`, also for the stored folder) and by Settings' Choose… (as its `FolderPicking`).
@MainActor
final class CoordinatorFolderChooser: FolderPicking {
    private let picker: any FolderPicking
    private let inspector: any CoordinatorHubFolderInspecting
    private let rejecter: any CoordinatorFolderRejecting

    init(
        picker: any FolderPicking,
        inspector: any CoordinatorHubFolderInspecting,
        rejecter: any CoordinatorFolderRejecting
    ) {
        self.picker = picker
        self.inspector = inspector
        self.rejecter = rejecter
    }

    /// The app's chooser: the open panel (starting in `startingDirectory()`), the disk and an alert.
    static func panel(startingDirectory: @escaping @MainActor () -> URL?) -> CoordinatorFolderChooser {
        CoordinatorFolderChooser(
            picker: OpenPanelFolderPicker.coordinatorFolder(startingDirectory: startingDirectory),
            inspector: FileManagerCoordinatorHubFolderInspector(),
            rejecter: AlertCoordinatorFolderRejecter()
        )
    }

    /// A picked folder that may be the hub; `nil` when the user cancelled the panel or the alert.
    func pickFolder() async -> URL? {
        while let folder = await picker.pickFolder() {
            guard await isProject(folder) else {
                return folder
            }
            guard await rejecter.chooseAnotherFolder(instead: folder) else {
                return nil
            }
        }
        return nil
    }

    /// `folder` when it may be the hub; else the user is told and what they pick instead is returned (`nil`: cancel).
    func vetted(_ folder: URL) async -> URL? {
        guard await isProject(folder) else {
            return folder
        }
        guard await rejecter.chooseAnotherFolder(instead: folder) else {
            return nil
        }
        return await pickFolder()
    }

    private func isProject(_ folder: URL) async -> Bool {
        await inspector.state(of: folder) == .projectNotHub
    }
}
