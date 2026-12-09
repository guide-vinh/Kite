import CoreKit
import Foundation

/// One visible row of the flattened file tree.
struct FileTreeRow: Sendable, Equatable, Identifiable {
    let node: FileNode
    /// Nesting level below the project root (root children are at 0).
    let depth: Int
    let isExpanded: Bool

    var id: URL {
        node.url
    }
}
