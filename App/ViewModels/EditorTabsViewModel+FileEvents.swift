import CoreKit
import Foundation

/// File system changes reaching the tabs: watcher events and app activation fan out to every tab (each one ignores
/// events for other folders; a tab not loaded yet has no document and does nothing); renames in the tree re-point
/// the tabs; a Move to Trash asks about unsaved tabs at or under the item first, then checks those tabs, which show
/// "deleted on disk" and keep their text.
extension EditorTabsViewModel {
    /// Passes a file system event to every tab.
    func handle(_ event: FileChangeEvent) async {
        for tab in tabs {
            await tab.editor.handle(event)
            if let diff = tab.diff, DiffRefreshFilter.isRelevant(event, to: tab.url) {
                diff.requestRefresh()
            }
        }
    }

    /// The app became active: every tab compares its file with the disk copy.
    func checkDiskOfAllTabs() async {
        for tab in tabs {
            await tab.editor.checkDisk()
            tab.diff?.requestRefresh()
        }
    }

    /// `old` was renamed to `new` (a file, or a folder): tabs at `old` or inside it now point at the new location,
    /// keeping their buffers, undo and unsaved changes. Persisted when a tab moved.
    func renamed(from old: URL, to new: URL) {
        let movedTabs = tabs.filter { $0.moved(from: old, to: new) }
        dropMarkdownPreviews(ofRenamed: movedTabs)
        if !movedTabs.isEmpty {
            persist()
        }
    }

    /// Before `item` goes to the Trash: asks once about the tabs with unsaved changes at or under it (Save /
    /// Don't Save / Cancel). Returns whether the trash may go on (Cancel or a failed save stops it).
    func confirmTrashing(_ item: URL) async -> Bool {
        let dirty = tabs.filter { $0.isDirty && $0.isAtOrInside(item) }
        guard !dirty.isEmpty else {
            return true
        }
        return await resolveUnsaved(dirty, reason: .moveToTrash) == .proceed
    }

    /// Before Mark resolved reads and stages `files`: asks once about their tabs with unsaved changes (Save / Don't
    /// Save / Cancel; review C-m5), as git takes the file on disk. Returns whether marking may go on.
    func confirmMarkingResolved(_ files: [URL]) async -> Bool {
        let dirty = tabs.filter { tab in tab.isDirty && files.contains { tab.isAtOrInside($0) } }
        guard !dirty.isEmpty else {
            return true
        }
        return await resolveUnsaved(dirty, reason: .markResolved) == .proceed
    }

    /// `item` was moved to the Trash: the tabs at or under it check the disk (and show "deleted on disk", keeping
    /// their text).
    func trashed(_ item: URL) async {
        for tab in tabs where tab.isAtOrInside(item) {
            await tab.editor.checkDisk()
        }
    }
}
