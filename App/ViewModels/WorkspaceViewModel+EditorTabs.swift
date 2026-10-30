import Foundation

/// The workspace's glue to its editor tabs: tree renames and trashes reach the tabs, and closing the window or
/// quitting asks once about every tab with unsaved changes.
extension WorkspaceViewModel {
    /// Asks Save All / Don't Save / Cancel about every tab with unsaved changes (window close, quit). Returns whether
    /// closing may go on.
    func confirmLeaving(_ reason: UnsavedChangesPrompt.Reason) async -> Bool {
        await editorTabs.confirmClosingAll(reason)
    }

    /// The project window is about to close. Without unsaved changes it may close at once (`true`); otherwise it
    /// stays open (`false`) while the user is asked, and `close` runs after Save All (when every save succeeded) or
    /// Don't Save.
    func shouldCloseWindow(_ close: @escaping @MainActor () -> Void) -> Bool {
        guard editorTabs.isDirty else {
            return true
        }
        Task { [editorTabs] in
            if await editorTabs.confirmClosingAll(.closeWindow) {
                close()
            }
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
    }
}
