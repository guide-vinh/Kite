import Foundation

/// What a dragged file tree row carries (step 50 W2): the item's file URL, so a terminal types its escaped path and
/// Finder or another app treats it as the file.
///
/// The row hands it to the list with `itemProvider`, so the list's table starts the drag. With `onDrag` the row's own
/// view started it while the table tracked the same press for its drag selection, and the two could hold the press at
/// once: after a straight up or down drag the table kept a highlight and the next row drag did not start. The table
/// drags its selected rows, so a drag that starts on a row that is not selected selects that row first
/// (`TreeRowPressMonitor`, Finder's rule); a drag of the selected row leaves the selection and rename alone.
enum FileTreeDragItem {
    /// The item provider of a drag of the row at `url`.
    static func provider(for url: URL) -> NSItemProvider {
        NSItemProvider(object: url as NSURL)
    }
}
