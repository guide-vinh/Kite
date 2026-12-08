import Foundation

/// What a dragged file tree row carries (step 50 W2): the item's file URL, so a terminal types its escaped path and
/// Finder or another app treats it as the file. Dragging changes neither the tree's selection nor rename.
enum FileTreeDragItem {
    /// The item provider of a drag of the row at `url`.
    static func provider(for url: URL) -> NSItemProvider {
        NSItemProvider(object: url as NSURL)
    }
}
