import CoreKit
import Foundation
import Observation

/// The Chat view's settings (CHATVIEW), one instance for the app: where Chat shows (`AppSettings.chatLayout`) and
/// Claude Code's config folder chosen by the user (`AppSettings.claudeConfigFolderOverride`). Settings → General →
/// AI agents shows both rows; the Chat's not-found state's Choose Folder… and every window's panes use the same
/// instance, so a change shows everywhere at once. The session locator reads the folder from the store at each look.
@MainActor
@Observable
final class ChatSettingsViewModel {
    var layout: ChatLayout {
        didSet { store.set(layout, for: AppSettings.chatLayout) }
    }

    /// The chosen folder's absolute path; `nil`: Automatic (the process's `CLAUDE_CONFIG_DIR`, the login shell's,
    /// then `~/.claude`).
    private(set) var claudeFolderPath: String?

    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let picker: any FolderPicking
    @ObservationIgnored private let home: URL

    /// - Parameters:
    ///   - picker: Choose…'s folder panel (`OpenPanelFolderPicker.claudeConfigFolder`, which shows hidden folders).
    ///   - home: the user's home folder, for the `~` of the shown path.
    init(store: any SettingsStore, picker: any FolderPicking, home: URL) {
        self.store = store
        self.picker = picker
        self.home = home
        layout = store.value(for: AppSettings.chatLayout)
        claudeFolderPath = store.value(for: AppSettings.claudeConfigFolderOverride)
    }

    /// The chosen folder with the home folder as `~`; `nil` while Automatic.
    var claudeFolderDisplayPath: String? {
        claudeFolderPath.map { ChatHomePath.abbreviate($0, home: home) }
    }

    /// Choose…: asks for a folder; a chosen one becomes the override. Returns whether one was chosen.
    @discardableResult
    func chooseClaudeFolder() async -> Bool {
        guard let folder = await picker.pickFolder(), folder.isFileURL else {
            return false
        }
        setClaudeFolder(folder.standardizedFileURL.path(percentEncoded: false))
        return true
    }

    /// Reset: back to Automatic.
    func resetClaudeFolder() {
        setClaudeFolder(nil)
    }

    /// Reads both values again (another window or a test changed the store).
    func refresh() {
        let stored = store.value(for: AppSettings.chatLayout)
        if stored != layout {
            layout = stored
        }
        let folder = store.value(for: AppSettings.claudeConfigFolderOverride)
        if folder != claudeFolderPath {
            claudeFolderPath = folder
        }
    }

    private func setClaudeFolder(_ path: String?) {
        claudeFolderPath = path
        store.set(path, for: AppSettings.claudeConfigFolderOverride)
    }
}
