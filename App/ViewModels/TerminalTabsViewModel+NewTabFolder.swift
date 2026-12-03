import CoreKit
import Foundation
import TerminalUI

/// ⌘T and "+" (FR-TERM-29): the new tab's shell starts in the project root, or, with Settings → Terminal → New tabs
/// open in → Current tab's folder, in the acting tab's current folder (`actingTab`: the terminal focused last, in the
/// panel or the editor area). That folder is the shell's own (libproc, both engines), read off the main actor within
/// `TerminalNewTabPlacement.folderReadTimeout`; the tab opens in the project root when there is no acting tab, its
/// shell has ended, or the folder is unreadable, too slow or gone. Any existing folder is used, also one outside the
/// project. Open Terminal Here and New AI Session pass or keep their own folder. Folder paths are never logged.
extension TerminalTabsViewModel {
    /// ⌘T: opens a tab at the end, selects it and starts its shell in `workingDirectory` (Open Terminal Here passes a
    /// folder) or, without one, where the setting says. Then calls `onUserOpenedTab` (the workspace shows the
    /// Terminal tool window). A tab that waits for the selected shell's folder opens once it is read (`pendingNewTab`).
    /// Refused room (git runs) hands the retry to `deferUserTab`.
    func newTab(workingDirectory: URL? = nil) {
        guard canCreateTab else {
            return
        }
        guard makeRoomForUserTab() else {
            deferUserTab { [weak self] in self?.newTab(workingDirectory: workingDirectory) }
            return
        }
        if workingDirectory == nil, let placement = newTabPlacement, placement.choice == .currentTabFolder,
           let session = actingTab.flatMap({ $0.isRunning ? $0.session : nil })
        {
            pendingNewTab = Task { [weak self] in
                let folder = await Self.currentFolder(of: session, placement: placement)
                self?.openUserTab(workingDirectory: folder)
            }
            return
        }
        openUserTab(workingDirectory: workingDirectory)
    }

    // MARK: Private

    /// Opens the tab and tells the workspace; nothing once the workspace closed or the environment is gone.
    private func openUserTab(workingDirectory: URL?) {
        guard canCreateTab else {
            return
        }
        if openTab(workingDirectory: workingDirectory) {
            onUserOpenedTab?()
        }
    }

    /// The shell's folder if it answers in time and still exists; `nil` (the project root) otherwise.
    private static func currentFolder(
        of session: any TerminalSession, placement: TerminalNewTabPlacement
    ) async -> URL? {
        guard let folder = await TerminalShellFolderRead.folder(of: session, timeout: placement.folderReadTimeout),
              await placement.folderExists(folder)
        else {
            return nil
        }
        return folder
    }
}
