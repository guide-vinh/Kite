import AppKit

/// `CoordinatorFolderRejecting` as an `NSAlert`: a sheet on the key window when there is one (the main thread keeps
/// running), else an app-modal alert. Names the folder and the missing marker; Choose Another Folder… is the default.
@MainActor
final class AlertCoordinatorFolderRejecter: CoordinatorFolderRejecting {
    func chooseAnotherFolder(instead folder: URL) async -> Bool {
        let alert = NSAlert()
        let path = (folder.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
        alert.messageText = String(
            localized: "coordinator.notHub.title",
            defaultValue: "“\(path)” looks like a project, not the coordinator hub"
        )
        let marker = CoordinatorHubFolderState.markerPath
        alert.informativeText = String(
            localized: "coordinator.notHub.message",
            defaultValue: """
            It has its own CLAUDE.md but no coordinator skill (\(marker)). Kite won’t change this folder or start \
            the coordinator in it. Choose the hub folder, or an empty folder to set one up.
            """
        )
        alert.addButton(
            withTitle: String(localized: "coordinator.notHub.chooseAnother", defaultValue: "Choose Another Folder…")
        )
        alert.addButton(withTitle: String(localized: "coordinator.notHub.cancel", defaultValue: "Cancel"))
        guard let window = NSApp.keyWindow, window.attachedSheet == nil else {
            return alert.runModal() == .alertFirstButtonReturn
        }
        return await alert.beginSheetModal(for: window) == .alertFirstButtonReturn
    }
}
