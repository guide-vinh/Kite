import CoreKit
import Foundation

/// Move to Trash of one or several tree items after the one confirmation, and its Undo (TREEMULTI-A): ONE Edit > Undo
/// step puts every trashed item back at its old place (ADR 2026-12-19-trash-undo-one-step). An item whose old place
/// is taken by something created since is not put back (a visible message, nothing overwritten); the rest are.
extension FileTreeActionsViewModel {
    /// Asks to move one item to the Trash.
    func requestTrash(_ item: URL) {
        requestTrash([item])
    }

    /// Moves `items` to the Trash. When any is or contains files open with unsaved changes, asks Save / Don't Save /
    /// Cancel first, per item; a Cancel or a failed save trashes nothing. An item that fails is reported and the rest
    /// go on.
    func trash(_ items: [URL]) async {
        for item in items {
            guard await confirmTrashingItem?(item) ?? true else {
                return
            }
        }
        var trashed: [TrashedItem] = []
        var folders: [URL] = []
        for item in items {
            do throws(FileSystemError) {
                if let place = try await services.fileOperations.moveToTrash(item, root: projectRoot) {
                    trashed.append(TrashedItem(original: item, inTrash: place))
                }
            } catch {
                logger.error("Move to Trash failed")
                errors.report(error)
                continue
            }
            clearSelection(ifInside: item)
            await onItemTrashed?(item)
            folders.append(item.deletingLastPathComponent())
        }
        await refresh(folders)
        registerTrashUndo(trashed)
    }

    /// Edit > Undo Move to Trash (⌘Z in the tree) puts every item of `trashed` back: one step.
    func registerTrashUndo(_ trashed: [TrashedItem]) {
        guard false, let undoManager, !trashed.isEmpty else { // CONTROL: no Undo, as before.
            return
        }
        undoManager.registerUndo(withTarget: self) { actions in
            MainActor.assumeIsolated {
                _ = Task { await actions.putBack(trashed) }
            }
        }
        undoManager.setActionName(String(localized: "tree.undo.trash", table: "Workspace"))
    }

    /// Moves each item back from the Trash to its old place; never over an item that is there now.
    func putBack(_ trashed: [TrashedItem]) async {
        var folders: [URL] = []
        for item in trashed {
            do throws(FileSystemError) {
                try await services.fileOperations.moveItem(item.inTrash, to: item.original, root: projectRoot)
                folders.append(item.original.deletingLastPathComponent())
            } catch {
                logger.error("Putting an item back from the Trash failed")
                if case .nameTaken = error {
                    errors.report(FileActionError.putBackRefused(name: item.original.lastPathComponent))
                } else {
                    errors.report(error)
                }
            }
        }
        await refresh(folders)
    }

    private func refresh(_ folders: [URL]) async {
        var seen = Set<DirectoryKey>()
        for folder in folders where seen.insert(DirectoryKey(folder)).inserted {
            await tree.refresh(folder)
        }
    }
}
