import CoreKit
import Foundation

/// Where files dropped on the file tree go (FR-TREE-24): into the folder row under the pointer, the folder that holds
/// the file row under it, or the project folder over the empty area. A package and a symlink count as files, as in the
/// context menu (FR-TREE-14), also a link the tree opens as a folder (`FileNode.isActionFolder`).
struct TreeDropTarget: Equatable, Sendable {
    /// The folder the copies go into.
    let folder: URL
    /// The collapsed folder row under the pointer, which opens after a short hover.
    let collapsed: FileNode?

    /// The target for the tree row at `index` of `rows` (`nil`: the empty area).
    static func at(_ index: Int?, in rows: [FileTreeRow], root: URL) -> TreeDropTarget {
        guard let index, rows.indices.contains(index) else {
            return TreeDropTarget(folder: root, collapsed: nil)
        }
        let row = rows[index]
        if row.node.isActionFolder {
            return TreeDropTarget(folder: row.node.url, collapsed: row.isExpanded ? nil : row.node)
        }
        let parent = row.depth == 0 ? root : row.node.url.deletingLastPathComponent()
        return TreeDropTarget(folder: parent, collapsed: nil)
    }

    /// Whether `row` is the target folder's own row or one inside it. Always `false` for the project folder, which has
    /// no row (the whole tree is marked instead).
    func covers(_ row: FileTreeRow, root: URL) -> Bool {
        guard !isRoot(root) else { return false }
        let folder = DirectoryKey(folder)
        let key = DirectoryKey(row.node.url)
        return key == folder || key.isDescendant(of: folder)
    }

    func isRoot(_ root: URL) -> Bool {
        DirectoryKey(folder) == DirectoryKey(root)
    }
}
