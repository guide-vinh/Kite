import CoreKit
import Foundation

/// The file tree's expanded folders across a relaunch (STATEFIX, `AppSettings.treeExpandedFolders`). After the root
/// is listed, the remembered folders are expanded again level by level, each only while its parent is expanded and
/// still lists it; a folder that is gone (deleted, renamed, now hidden or ignored) is dropped from the record. From
/// then on every change of the expansion is written.
extension FileTreeViewModel {
    /// Expands the folders remembered for this project, once; then writes the expansion that came back.
    func restoreExpansion() async {
        guard !expansionMemory.hasRestored else {
            return
        }
        let stored = TreeExpansionRecord.record(for: root, in: store.value(for: AppSettings.treeExpandedFolders))
        for level in stored?.levels ?? [] {
            let folders = level.compactMap(restorableFolder)
            for folder in folders {
                expanded.insert(DirectoryKey(folder))
            }
            await reload(folders)
        }
        expansionMemory.hasRestored = true
        rebuildRows() // Writes the expansion: the folders that did not come back are dropped.
    }

    /// Writes the expanded folders when they changed since the last write (not before the restore).
    func persistExpansion() {
        guard expansionMemory.hasRestored else {
            return
        }
        let record = TreeExpansionRecord(project: root, folders: expanded.compactMap { $0.relativePath(from: rootKey) })
        guard record.folders != expansionMemory.written else {
            return
        }
        expansionMemory.written = record.folders
        store.set(
            TreeExpansionRecord.storing(
                record, in: store.value(for: AppSettings.treeExpandedFolders), limit: Limits.maxRememberedStateProjects
            ),
            for: AppSettings.treeExpandedFolders
        )
    }

    /// The folder at `relative` inside the root when its parent is expanded (or the root) and lists it as a folder.
    private func restorableFolder(_ relative: String) -> URL? {
        let url = root.appending(path: relative, directoryHint: .isDirectory)
        let key = DirectoryKey(url)
        let parent = DirectoryKey(url.deletingLastPathComponent())
        guard key.isDescendant(of: rootKey), parent == rootKey || expanded.contains(parent),
              loaded[parent]?.children.contains(where: { $0.isExpandable && DirectoryKey($0.url) == key }) == true
        else {
            return nil
        }
        return url
    }
}
