import AppKit
import CoreKit
import Foundation
import UniformTypeIdentifiers

/// Finder's Copy, Paste and Duplicate on the tree's selected row (BASICS3 F17, F18) and Undo of a rename (F16). The
/// copies go through the drop's import (`FileTreeDropViewModel`): a taken name asks Replace / Keep Both / Stop, and an
/// item pasted into its own folder gets a copy name ("notes copy.txt"), as in Finder.
extension FileTreeActionsViewModel {
    /// The word of a copy's name ("notes copy.txt"), localized.
    static var copyWord: String {
        String(localized: "tree.duplicate.copyWord", table: "Workspace")
    }

    /// ⌘C in the tree: puts the selected item on the clipboard as a file; returns it for the Edit menu's Copy.
    ///
    /// The provider holds the item's URL as data, not the file: SwiftUI writes a file provider to the clipboard as
    /// a copy of the file in its drag cache (run 48511081449 f04: "…/Caches/com.apple.SwiftUI.Drag-…/two.txt"
    /// beside the row's own URL), and ⌘V then pasted that copy too and asked "two.txt already exists".
    func copySelection() -> [NSItemProvider] {
        guard let item = selectedItem() else {
            return []
        }
        services.pasteboard.write(fileURLs: [item])
        return [Self.urlProvider(for: item)]
    }

    /// A provider of `item`'s file URL (`public.file-url`), with no file representation to copy.
    static func urlProvider(for item: URL) -> NSItemProvider {
        let provider = NSItemProvider()
        let data = item.absoluteURL.dataRepresentation
        let type = UTType.fileURL.identifier
        provider.registerDataRepresentation(forTypeIdentifier: type, visibility: .all) { done in
            done(data, nil)
            return nil
        }
        return provider
    }

    /// ⌘V in the tree: copies the files on the clipboard into the selected folder (a selected file: its folder; no
    /// selection: the project root). A file on the clipboard twice is copied once: the tree's ⌘C leaves the row on
    /// the general pasteboard twice, its own write and SwiftUI's write of `copySelection()`'s provider. The two may
    /// spell the path differently (`/var/…`, `/private/var/…`), so they are compared with symbolic links resolved.
    /// Returns the work (awaited by tests).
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
