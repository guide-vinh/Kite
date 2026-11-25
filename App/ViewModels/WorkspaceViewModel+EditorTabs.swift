import Foundation

/// The workspace's glue to its editor tabs: tree renames and trashes reach the tabs, and closing the window or
/// quitting asks once about every tab with unsaved changes.
extension WorkspaceViewModel {
    /// Asks Save All / Don't Save / Cancel about every tab with unsaved changes (window close, quit). Returns whether
    /// closing may go on.
    func confirmLeaving(_ reason: UnsavedChangesPrompt.Reason) async -> Bool {
        await editorTabs.confirmClosingAll(reason)
    }

    /// The project window is about to close. Without unsaved changes and without running terminal sessions it may
    /// close at once (`true`). Otherwise it stays open (`false`): the terminal tabs are probed and, if any runs more
    /// than its idle shell, Terminate / Cancel is asked first; then, if tabs are (still) dirty, Save All / Don't Save
    /// / Cancel. `close` runs once every question allowed it (an idle-shell-only window closes without a question).
    /// `scope` is what the Terminate / Cancel question says is closing: the window, or (Close Project on one of
    /// several projects in a window) only this project. The outcome goes to `closeAnswer` (G5's Remove Worktree…).
    func shouldCloseWindow(
        scope: TerminalTerminationPrompt.Scope = .window,
        _ close: @escaping @MainActor () -> Void
    ) -> Bool {
        closeAnswer.guardStarted()
        guard editorTabs.isDirty || terminal.hasRunningSessions else {
            closeAnswer.report(true)
            return true
        }
        Task { [editorTabs, terminal, closeAnswer] in
            guard await terminal.confirmTermination(scope: scope) else {
                closeAnswer.report(false)
                return
            }
            if editorTabs.isDirty, await !editorTabs.confirmClosingAll(.closeWindow) {
                closeAnswer.report(false)
                return
            }
            close()
            closeAnswer.report(true)
        }
        return false
    }

    /// File actions reach the tabs: a rename re-points every tab at or under the renamed item; before a Move to
    /// Trash, the tabs with unsaved changes at or under the item are asked about once (Save / Don't Save / Cancel);
    /// after it, those tabs show "deleted on disk" and keep their text.
    func connectEditorTabs() {
        actions.onItemRenamed = { [weak self] old, new in
            self?.editorTabs.renamed(from: old, to: new)
        }
        actions.confirmTrashingItem = { [weak self] item in
            await self?.editorTabs.confirmTrashing(item) ?? true
        }
        actions.onItemTrashed = { [weak self] item in
            await self?.editorTabs.trashed(item)
        }
        changes.confirmTrashingItem = { [weak self] item in
            await self?.editorTabs.confirmTrashing(item) ?? true
        }
        let conflicts = ConflictRegionCounter(text: editorTabs.service)
        changes.countConflicts = { await conflicts.regions(in: $0) } // Mark resolved asks first (review B-m7).
        changes.confirmMarkingResolved = { [weak self] files in
            await self?.editorTabs.confirmMarkingResolved(files) ?? true
        }
        changes.isProjectShown = { [weak self] in
            self?.focusMemory.isShown ?? false
        }
        changes.onItemTrashed = { [weak self] item in
            await self?.editorTabs.trashed(item)
            await self?.tree.refresh(item.deletingLastPathComponent())
        }
        editorTabs.onOpenLinkedFile = { [weak self] url in
            self?.open(url: url, line: 1, column: 1) // A file linked from a Markdown preview, opened like a click.
        }
    }
}
