import CoreKit
import Foundation

/// What a context menu was opened on.
enum FileContextTarget: Equatable, Sendable {
    /// A row of the file tree.
    case treeItem(FileNode)
    /// Several selected rows of the file tree (two or more, in tree order; TREEMULTI-A).
    case treeItems([FileNode])
    /// The empty area of the file tree: the project root.
    case treeBackground
    /// A row of the Changes list: its absolute URL and whether the file is still on disk (not deleted).
    case change(url: URL, exists: Bool)
}
