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
    /// Where the tabs' output is saved for the next launch (FR-TERM-25); `nil` (tests that do not need it, and the app
    /// when Application Support is unknown or under tests): output is neither saved nor restored.
    var scrollback: (any TerminalScrollbackStoring)?
    /// The AI sessions to start again after an update relaunch (AUTORESUME, `+UpdateResume`); `nil` (tests that do not
    /// need it): none, the restored tabs only offer Resume.
    var updateResumes: UpdateRelaunchResumes?

    /// The app's memory: `store`, the file system checked off the main actor, and the saved output in `scrollback`.
    static func live(
        store: any SettingsStore, scrollback: (any TerminalScrollbackStoring)? = nil,
        updateResumes: UpdateRelaunchResumes? = nil
    ) -> Self {
        Self(
            store: store, folderExists: { url in await Self.directoryExists(url) }, scrollback: scrollback,
            updateResumes: updateResumes
        )
    }

    /// Whether `url` is an existing folder, checked off the main actor (also used by `TerminalNewTabPlacement`).
    @concurrent
    static func directoryExists(_ url: URL) async -> Bool {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isDirectory)
        return exists && isDirectory.boolValue
    }
}
