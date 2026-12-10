import Foundation

/// The open file renamed by a file action in this window: the document follows a rename of the file or of a folder
/// above it (buffer, unsaved changes and undo kept). A Move to Trash is handled by the tab, which keeps the text and
/// shows "deleted on disk" (`EditorTabsViewModel+FileEvents`).
extension EditorViewModel {
    /// `old` was renamed to `new`: when the open document is `old` or lies inside it, its URL follows. Returns the
    /// document's new URL, or `nil` when the rename does not affect it.
    @discardableResult
    func documentMoved(from old: URL, to new: URL) -> URL? {
        if let preview = image, let moved = MovedURL.rebased(preview.url, from: old, to: new) {
            preview.url = moved // An open image follows like a document.
            return moved
        }
        guard let url = document?.url, let moved = MovedURL.rebased(url, from: old, to: new) else {
            return nil
        }
        document?.url = moved
        logger.debug("The open document moved to \(moved.path(percentEncoded: false), privacy: .private)")
        return moved
    }
}
