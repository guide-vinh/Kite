import CoreKit
import Foundation

/// What a terminal panel needs to remember its tabs and restore them (`TerminalTabsViewModel+Restore`): the settings
/// store and a folder check that runs off the main actor. A panel made without one (tests, renders) never reads or
/// writes `AppSettings.terminalOpenTabs`.
struct TerminalTabsMemory: Sendable {
    let store: any SettingsStore
    /// Whether the folder still exists (a directory); asked once per remembered tab at restore.
    let folderExists: @Sendable (URL) async -> Bool
    /// The longest one shell folder read may take (`Timing.terminalFolderReadTimeout` in the app).
    var folderReadTimeout: Duration = Timing.terminalFolderReadTimeout

    /// The app's memory: `store`, and the file system checked off the main actor.
    static func live(store: any SettingsStore) -> Self {
        Self(store: store, folderExists: { url in await Self.directoryExists(url) })
    }

    /// Whether `url` is an existing folder, checked off the main actor (also used by `TerminalNewTabPlacement`).
    @concurrent
    static func directoryExists(_ url: URL) async -> Bool {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isDirectory)
        return exists && isDirectory.boolValue
    }
}
