import AppKit

/// Forwards `NSTextStorage` character edits to a closure (the storage delegate must be an `NSObject`, the buffer is
/// an `@Observable` Swift class).
@MainActor
final class TextStorageEditRelay: NSObject, @preconcurrency NSTextStorageDelegate {
    /// Called with the edited range in the new text and the length change, after the storage changed and before
    /// its layout managers process the edit.
    var onCharactersEdited: ((NSRange, Int) -> Void)?

    func textStorage(
        _: NSTextStorage,
        didProcessEditing editedMask: NSTextStorageEditActions,
        range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else {
            return
        }
        onCharactersEdited?(editedRange, delta)
    }
}
