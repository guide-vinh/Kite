import CoreKit
import Foundation

/// File system changes reaching the tabs: watcher events and app activation fan out to every tab (each one ignores
/// events for other folders; a tab not loaded yet has no document and does nothing); renames in the tree re-point
/// the tabs; a Move to Trash checks the tabs at or under the trashed item, which then show "deleted on disk".
extension EditorTabsViewModel {
    /// Passes a file system event to every tab.
    func handle(_ event: FileChangeEvent) async {
        for tab in tabs {
            await tab.editor.handle(event)
        }
    }

    /// The app became active: every tab compares its file with the disk copy.
    func checkDiskOfAllTabs() async {
        for tab in tabs {
            await tab.editor.checkDisk()
        }
    }

    /// `old` was renamed to `new` (a file, or a folder): tabs at `old` or inside it now point at the new location,
    /// keeping their buffers, undo and unsaved changes. Persisted when a tab moved.
    func renamed(from old: URL, to new: URL) {
        var moved = false
        for tab in tabs {
            if let renamed = Self.renamedURL(tab.url, from: old, to: new) {
                tab.repoint(to: renamed)
                moved = true
            }
        }
        if moved {
            persist()
        }
    }

    /// `item` was moved to the Trash: the tabs at or under it check the disk (and show "deleted on disk").
    func trashed(_ item: URL) async {
        let itemKey = DirectoryKey(item)
        for tab in tabs {
            let key = DirectoryKey(tab.url)
            if key == itemKey || key.isDescendant(of: itemKey) {
                await tab.editor.checkDisk()
            }
        }
    }

    /// `url` after `old` was renamed to `new`: `new` itself, `new` plus the rest of the path for an item inside
    /// `old`, or `nil` when `url` is neither.
    static func renamedURL(_ url: URL, from old: URL, to new: URL) -> URL? {
        let key = DirectoryKey(url)
        let oldKey = DirectoryKey(old)
        if key == oldKey {
            return new
        }
        guard key.isDescendant(of: oldKey) else {
            return nil
        }
        let depth = URL(filePath: oldKey.path).pathComponents.count
        let rest = URL(filePath: key.path).pathComponents.dropFirst(depth)
        return rest.reduce(new) { $0.appending(path: $1, directoryHint: .inferFromPath) }
    }
}
