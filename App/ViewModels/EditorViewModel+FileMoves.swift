import Foundation

/// The open file renamed or moved to the Trash by a file action in this window: the document follows a rename
/// (buffer, unsaved changes and undo kept) and closes once its file is in the Trash.
extension EditorViewModel {
    /// Whether the open document is `item` or lies inside it.
    func documentIsInside(_ item: URL) -> Bool {
        guard let url = document?.url else {
            return false
        }
        return MovedURL.rebased(url, from: item, to: item) != nil
    }

    /// `old` was renamed to `new`: when the open document is `old` or lies inside it, its URL follows. Returns the
    /// document's new URL, or `nil` when the rename does not affect it.
    @discardableResult
    func documentMoved(from old: URL, to new: URL) -> URL? {
        guard let url = document?.url, let moved = MovedURL.rebased(url, from: old, to: new) else {
            return nil
        }
        document?.url = moved
        logger.debug("The open document moved to \(moved.path(percentEncoded: false), privacy: .private)")
        return moved
    }

    /// `item` was moved to the Trash: closes the document when it was `item` or inside it (the user already chose
    /// Save or Don't Save for unsaved changes).
    func documentTrashed(_ item: URL) {
        guard documentIsInside(item) else {
            return
        }
        show(nil, notice: nil)
    }
}
