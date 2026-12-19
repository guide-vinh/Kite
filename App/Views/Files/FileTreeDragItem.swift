import Foundation

/// What a dragged file tree row carries (step 50 W2): the item's file URL, so a terminal types its escaped path and
/// Finder or another app treats it as the file.
///
/// The row hands it to the list with `itemProvider`, so the list's table starts the drag. With `onDrag` the row's own
/// view started it while the table tracked the same press for its drag selection, and the two could hold the press at
/// once: after a straight up or down drag the table kept a highlight and the next row drag did not start. The press
/// goes straight to the table (`TreeRowPressMonitor`): held back by the rows' gestures, the table dragged the row under
/// the pointer once it moved (the row below on a drag going down).
enum FileTreeDragItem {
    /// The item provider of a drag of the row at `url`.
    static func provider(for url: URL) -> NSItemProvider {
        NSItemProvider(object: url as NSURL)
    }
}
