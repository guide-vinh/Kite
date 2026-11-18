import AppKit

/// `FolderPicking` backed by `NSOpenPanel`, shown non-modally (`begin`) so the main thread is never blocked.
@MainActor
final class OpenPanelFolderPicker: FolderPicking {
    /// The panel's button and message (`nil`: Open Folder…'s), and whether it offers New Folder.
    private let prompt: String?
    private let message: String?
    private let canCreateFolders: Bool

    init(prompt: String? = nil, message: String? = nil, canCreateFolders: Bool = false) {
        self.prompt = prompt
        self.message = message
        self.canCreateFolders = canCreateFolders
    }

    /// The picker of the coordinator hub's folder (step 52): its message says what the folder is for, and a new
    /// folder can be made for it.
    static func coordinatorFolder() -> OpenPanelFolderPicker {
        OpenPanelFolderPicker(
            prompt: String(localized: "panel.coordinatorFolder.prompt", defaultValue: "Choose"),
            message: String(
                localized: "panel.coordinatorFolder.message",
                defaultValue: "Choose the coordinator’s hub folder. Kite opens it and starts the coordinator there."
            ),
            canCreateFolders: true
        )
    }

    func pickFolder() async -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = canCreateFolders
        panel.prompt = prompt ?? String(localized: "panel.openFolder.prompt")
        panel.message = message ?? String(localized: "panel.openFolder.message")
        return await withCheckedContinuation { continuation in
            panel.begin { response in
                continuation.resume(returning: response == .OK ? panel.url : nil)
            }
        }
    }
}
