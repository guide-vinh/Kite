import CoreKit
import Foundation

/// What a terminal panel needs to start ⌘T and "+" tabs in the selected tab's folder
/// (`TerminalTabsViewModel+NewTabFolder`): the setting, a folder check off the main actor and the read timeout. A
/// panel made without one (tests, renders) always opens new tabs in the project root.
struct TerminalNewTabPlacement: Sendable {
    /// Where `AppSettings.terminalNewTabFolder` is read, at each new tab.
    let store: any SettingsStore
    /// Whether the folder still exists (a directory).
    let folderExists: @Sendable (URL) async -> Bool
    /// The longest the selected shell's folder read may take before the tab opens in the project root.
    var folderReadTimeout: Duration = Timing.terminalFolderReadTimeout

    /// The app's placement: `store`, and the file system checked off the main actor.
    static func live(store: any SettingsStore) -> Self {
        Self(store: store, folderExists: { url in await TerminalTabsMemory.directoryExists(url) })
    }

    /// The setting now.
    var choice: TerminalNewTabFolder {
        store.value(for: AppSettings.terminalNewTabFolder)
    }
}
