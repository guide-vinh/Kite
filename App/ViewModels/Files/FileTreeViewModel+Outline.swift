import Foundation

/// The outline moves of the Files tree (FIXBASICS), as in Finder: a double click on a folder row and → open it, ←
/// closes it; ← on a file or a closed folder goes to the folder it is in. Whether a folder is open is asked of
/// `isExpanded(_:)`, not of its row: while a folder being opened is still listed, its row says closed.
extension FileTreeViewModel {
    /// A double click on the row at `url`: opens or closes a folder; `false` for a file (the caller opens it).
    func toggleFolder(at url: URL) async -> Bool {
        guard let row = row(at: url), row.node.isExpandable else {
            return false
        }
        await toggleExpansion(of: row.node)
        return true
    }

    /// ⌘↓ on the row at `url` (Finder's Open): a closed folder opens, an open one stays open. Returns `false` when the
    /// row is not a folder (the view opens the file in a tab).
    func openRow(at url: URL) async -> Bool {
        guard let row = row(at: url), row.node.isExpandable else {
            return false
        }
        if !isExpanded(url) {
            await toggleExpansion(of: row.node)
        }
        return true
    }

    /// → (`opens`) or ← on the row at `url`. → opens a closed folder; ← closes an open one. Returns the row to select
    /// instead: for ← on a file or a closed folder, the folder it is in when that folder is a row; else `nil`.
    func moveByArrow(opens: Bool, at url: URL) async -> URL? {
        guard let row = row(at: url) else {
            return nil
        }
        if row.node.isExpandable, isExpanded(url) != opens {
            await toggleExpansion(of: row.node)
            return nil
        }
        guard !opens else {
            return nil
        }
        return self.row(at: url.deletingLastPathComponent())?.id
    }
}
