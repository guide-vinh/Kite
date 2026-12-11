import CoreKit
import Foundation
import TerminalUI

/// Reopen Closed Tab for terminal tabs (REOPENTAB, ADR 2026-12-11-reopen-closed-tab). A tab the user closes is handed
/// to `onClosedForReopen` just before its shell ends: its last known folder (read once more after Terminate, when it
/// was running), its custom name, its position and, while Restore terminal output is on, its output read into memory
/// (the newest `Limits.maxRestoredScrollbackLines` / `maxRestoredScrollbackBytes`; no file, FR-TERM-25). Reopening
/// starts a fresh shell there the launch restore's way (`makeTab`, `restoredScrollback`, `launch`): no command runs
/// again and no AI session resumes.
extension TerminalTabsViewModel {
    /// A running tab about to close: reads its shell's folder, so it comes back where the shell was. Nothing when no
    /// one keeps closed tabs (`onClosedForReopen` unset).
    func readFolderForReopen(of id: UUID) async {
        guard onClosedForReopen != nil, let tab = tabs.first(where: { $0.id == id }), tab.isRunning,
              let session = tab.session
        else {
            return
        }
        let timeout = memory?.folderReadTimeout ?? Timing.terminalFolderReadTimeout
        if let folder = await TerminalShellFolderRead.folder(of: session, timeout: timeout) {
            tab.lastKnownFolder = folder
        }
    }

    /// `closeTab`: hands `tab` (still in `tabs`, its shell not ended yet) to `onClosedForReopen`.
    func noteClosedForReopen(_ tab: TerminalTab, at index: Int) {
        guard let onClosedForReopen else {
            return
        }
        let output = keepsOutputForReopen ? tab.session.map { session in
            Task {
                await session.scrollbackText(
                    maxLines: Limits.maxRestoredScrollbackLines, maxBytes: Limits.maxRestoredScrollbackBytes
                )
            }
        } : nil
        let closed = ClosedTerminalTab(
            folder: tab.lastKnownFolder ?? tab.workingDirectory, customName: tab.customName, index: index,
            output: output, closedAt: .now
        )
        onClosedForReopen(closed, tab.id)
    }

    /// Opens `closed` again: a fresh shell in its folder (the project root when the folder is gone), named as it was,
    /// with its kept output above the prompt; at its old position in the panel (selected there), or in the editor
    /// area when it was there or terminals show as tabs (`onEditorAreaTabsAdded`, `.reopened`). `nil` while the
    /// environment is loading or after close.
    @discardableResult
    func reopen(_ closed: ClosedTerminalTab) async -> TerminalTab? {
        let folder = await existingFolderForReopen(closed.folder)
        let output = await closed.output?.value
        guard let environment, !isClosed else {
            return nil
        }
        let tab = makeTab(workingDirectory: folder)
        tab.lastKnownFolder = folder
        tab.rename(to: closed.customName ?? "")
        if let output, !output.isEmpty {
            tab.restoredScrollback = TerminalSavedScrollback(text: output, savedAt: closed.closedAt)
        }
        tab.isInEditorArea = closed.editorPlace != nil || showsTerminalsAsTabs
        var order = tabs
        order.insert(tab, at: min(max(closed.index, 0), order.count))
        setTabOrder(order)
        if !tab.isInEditorArea {
            select(id: tab.id)
        }
        launch(in: tab, environment: environment)
        tabsDidChange()
        if tab.isInEditorArea {
            onEditorAreaTabsAdded?([tab], .reopened(closed.editorPlace))
        }
        return tab
    }

    // MARK: Private

    /// Restore terminal output is on (the store's; off without one, as in tests and renders).
    private var keepsOutputForReopen: Bool {
        memory?.store.value(for: AppSettings.terminalRestoresScrollback) ?? false
    }

    /// `folder` while it is still a folder; `nil` (the project root) otherwise.
    private func existingFolderForReopen(_ folder: URL?) async -> URL? {
        guard let folder else {
            return nil
        }
        let exists = memory?.folderExists ?? { url in await TerminalTabsMemory.directoryExists(url) }
        return await exists(folder) ? folder : nil
    }
}
