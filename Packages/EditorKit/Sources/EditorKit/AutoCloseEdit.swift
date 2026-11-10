/// What typing one character does with auto-close on (`AutoCloser`, pure; the text view applies it).
enum AutoCloseEdit: Equatable {
    /// Apply `edit` as one undo step; `closerOffset` is the inserted closer to remember (type over, delete with its
    /// opener), `nil` when the selection was wrapped.
    case insert(LineEdit, closerOffset: Int?)
    /// The typed closer is the auto-inserted one at the caret: move the caret past it, change no text.
    case typeOver(caret: Int)
}
