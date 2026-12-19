import Foundation

/// An item moved to the Trash from the tree and where it went: what Undo of Move to Trash puts back.
struct TrashedItem: Equatable, Sendable {
    /// Where the item was in the project.
    let original: URL
    /// Where it is in the Trash.
    let inTrash: URL
}
