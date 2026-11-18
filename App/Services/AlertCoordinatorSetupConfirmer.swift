import AppKit

/// `CoordinatorSetupConfirming` as an `NSAlert`: a sheet on the key window when there is one (the main thread keeps
/// running), else an app-modal alert. Names the folder and lists the files that would be written; existing files are
/// kept.
@MainActor
final class AlertCoordinatorSetupConfirmer: CoordinatorSetupConfirming {
    func confirmSetup(in hub: URL) async -> Bool {
        let alert = NSAlert()
        let folder = (hub.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
        alert.messageText = String(
            localized: "coordinator.setup.title", defaultValue: "Set up a coordinator hub in “\(folder)”?"
        )
        let files = HubTemplateFile.allCases.map(\.destinationPath).joined(separator: ", ")
        alert.informativeText = String(
            localized: "coordinator.setup.message",
            defaultValue: "Kite will write \(files). Files that already exist are kept."
        )
        alert.addButton(withTitle: String(localized: "coordinator.setup.confirm", defaultValue: "Set Up"))
        alert.addButton(withTitle: String(localized: "coordinator.setup.cancel", defaultValue: "Cancel"))
        guard let window = NSApp.keyWindow, window.attachedSheet == nil else {
            return alert.runModal() == .alertFirstButtonReturn
        }
        return await alert.beginSheetModal(for: window) == .alertFirstButtonReturn
    }
}
