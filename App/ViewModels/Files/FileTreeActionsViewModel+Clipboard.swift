import AppKit
import CoreKit
import Foundation

/// Finder's Copy, Paste and Duplicate on the tree's selected row (BASICS3 F17, F18) and Undo of a rename (F16). The
/// copies go through the drop's import (`FileTreeDropViewModel`): a taken name asks Replace / Keep Both / Stop, and an
/// item pasted into its own folder gets a copy name ("notes copy.txt"), as in Finder.
extension FileTreeActionsViewModel {
    /// The word of a copy's name ("notes copy.txt"), localized.
    static var copyWord: String {
        String(localized: "tree.duplicate.copyWord", table: "Workspace")
    }

    /// ⌘C in the tree: puts the selected item on the clipboard as a file; returns it for the Edit menu's Copy.
    func copySelection() -> [NSItemProvider] {
        guard let item = selectedItem() else {
            return []
        }
        services.pasteboard.write(fileURLs: [item])
        return [NSItemProvider(object: item as NSURL)]
    }

    /// ⌘V in the tree: copies the files on the clipboard into the selected folder (a selected file: its folder; no
    /// selection: the project root). A file on the clipboard twice is copied once: in a Release build the tree's ⌘C
    /// leaves the row on the general pasteboard twice, its own write and SwiftUI's copy of `copySelection()`'s
    /// provider (run 48497137390 f04: the second copy asked "two.txt already exists in sub"). The two may spell the
    /// path differently (`/var/…` and `/private/var/…`, run 48504565731), so they are compared with symbolic links
    /// resolved. Returns the work (awaited by tests).
    @discardableResult
    func paste() -> Task<Void, Never>? {
        var seen = Set<DirectoryKey>()
        let items = services.pasteboard.fileURLs().filter {
            seen.insert(DirectoryKey($0.resolvingSymlinksInPath())).inserted
        }
        guard !items.isEmpty else {
            return nil
        }
        return drops.drop(items, into: pasteFolder(), copyWord: Self.copyWord)
    }

    /// ⌘D in the tree: copies the selected item beside itself under a copy name. Returns the work (awaited by tests).
    @discardableResult
    func duplicateSelection() -> Task<Void, Never>? {
        guard let item = selectedItem() else {
            return nil
        }
        return drops.drop([item], into: item.deletingLastPathComponent(), copyWord: Self.copyWord)
    }

    /// The item at `renamed` was renamed from `original`: Edit > Undo Rename (⌘Z in the tree) renames it back, and
    /// its Redo renames it again.
    func registerRenameUndo(_ renamed: URL, back original: URL) {
        guard let undoManager else {
            return
        }
        undoManager.registerUndo(withTarget: self) { actions in
            MainActor.assumeIsolated {
                actions.registerRenameUndo(original, back: renamed)
                Task { await actions.rename(renamed, backTo: original) }
            }
        }
        undoManager.setActionName(String(localized: "tree.undo.rename", table: "Workspace"))
    }

    private func rename(_ item: URL, backTo original: URL) async {
        do throws(FileSystemError) {
            let url = try await services.fileOperations.rename(
                item, to: original.lastPathComponent, root: projectRoot
            )
            onItemRenamed?(item, url)
            await tree.reveal(url)
            onSelect?(url)
        } catch {
            logger.error("Undoing a rename failed")
            errors.report(error)
        }
    }

    /// The selected row's item; `nil` without a selected row (the project root is never one).
    private func selectedItem() -> URL? {
        guard let selection = currentSelection?(), node(at: selection) != nil,
              DirectoryKey(selection) != DirectoryKey(projectRoot)
        else {
            return nil
        }
        return selection
    }

    private func pasteFolder() -> URL {
        guard let selection = currentSelection?(), let node = node(at: selection) else {
            return projectRoot
        }
        return node.isActionFolder ? node.url : node.url.deletingLastPathComponent()
    }
}
