import AppKit

/// `FilePicking` backed by `NSOpenPanel`: files only, several at once, shown non-modally (`begin`) so the main thread
/// is never blocked (File > Open File…, FR-PRJ-11). `OpenPanelFolderPicker` stays the folder picker.
@MainActor
final class OpenPanelFilePicker: FilePicking {
    func pickFiles() async -> [URL] {
        let panel = NSOpenPanel()
        configure(panel)
        return await withCheckedContinuation { continuation in
            panel.begin { response in
                continuation.resume(returning: response == .OK ? panel.urls : [])
            }
        }
    }

    /// The panel's settings (tests read them without showing the panel).
    func configure(_ panel: NSOpenPanel) {
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.canCreateDirectories = false
        panel.prompt = String(localized: "panel.openFile.prompt", defaultValue: "Open")
        panel.message = String(
            localized: "panel.openFile.message",
            defaultValue: "Choose files to open in the editor."
        )
    }
}
