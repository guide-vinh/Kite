import AppKit

/// `FolderPicking` backed by `NSOpenPanel`, shown non-modally (`begin`) so the main thread is never blocked.
@MainActor
final class OpenPanelFolderPicker: FolderPicking {
    func pickFolder() async -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = String(localized: "panel.openFolder.prompt")
        panel.message = String(localized: "panel.openFolder.message")
        return await withCheckedContinuation { continuation in
            panel.begin { response in
                continuation.resume(returning: response == .OK ? panel.url : nil)
            }
        }
    }
}
