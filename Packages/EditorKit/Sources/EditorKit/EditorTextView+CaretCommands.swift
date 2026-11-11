import AppKit

/// What the keys do with several carets (`multiCarets`): typing, Return, Tab, Shift-Tab, Delete and Forward Delete
/// edit at every caret as ONE undo step (`CaretEditing`); the arrow keys, ⌥-arrows and ⌘-arrows (with or without ⇧)
/// move every caret, merging the ones that meet; Escape returns to the primary caret. Copy joins the selections with
/// line breaks, Cut deletes them, Paste gives each caret one line when the clipboard has one per caret.
///
/// Auto-close and type-over are skipped with several carets (a bracket is typed as it is). A read-only editor keeps its
/// carets and moves them, but refuses every edit. Any other command (e.g. ⌥⌫, Select All, the input method's marked
/// text) first returns to the primary caret and then runs as usual, so it acts on that caret only.
extension EditorTextView {
    /// Runs the key command `selector` on every caret; `false` when it is not a multi-caret command.
    func performCaretCommand(_ selector: Selector, on carets: CaretSet) -> Bool {
        if let (motion, extending) = Self.caretMotion(for: selector) {
            moveCarets(motion, extending: extending)
            return true
        }
        let text = textStorage?.mutableString ?? NSMutableString()
        switch selector {
        case #selector(insertNewline(_:)), #selector(insertNewlineIgnoringFieldEditor(_:)):
            applyCaretEdit(CaretEditing.newline(at: carets, in: text))
        case #selector(insertTab(_:)):
            applyCaretEdit(CaretEditing.tab(at: carets, in: text, tabWidth: tabWidth, usesSpaces: insertsSpacesForTab))
        case #selector(insertBacktab(_:)):
            applyCaretEdit(CaretEditing.outdent(at: carets, in: text, tabWidth: tabWidth))
        case #selector(deleteBackward(_:)):
            applyCaretEdit(CaretEditing.delete(at: carets, in: text, forward: false))
        case #selector(deleteForward(_:)):
            applyCaretEdit(CaretEditing.delete(at: carets, in: text, forward: true))
        case #selector(cancelOperation(_:)):
            collapseCarets()
        default:
            return false
        }
        return true
    }

    /// Commands that leave the carets alone (scrolling): they run without returning to one caret first.
    static func keepsCarets(_ selector: Selector) -> Bool {
        let name = NSStringFromSelector(selector)
        return name == "noop:" || name.hasPrefix("scroll") || selector == #selector(centerSelectionInVisibleArea(_:))
    }

    /// Types `string` at every caret.
    func insertAtCarets(_ string: String, carets: CaretSet) {
        applyCaretEdit(CaretEditing.insert(string, at: carets))
    }

    /// Copy with several carets: the selections joined with line breaks; nothing when all are empty.
    func copyCarets(_ carets: CaretSet) {
        guard let text = textStorage?.mutableString, let copied = CaretClipboard.copiedText(of: carets, in: text) else {
            return
        }
        caretPasteboard.clearContents()
        caretPasteboard.setString(copied, forType: .string)
    }

    /// Cut with several carets: Copy, then the selections deleted as one undo step.
    func cutCarets(_ carets: CaretSet) {
        guard isEditable else {
            return
        }
        copyCarets(carets)
        applyCaretEdit(CaretClipboard.cut(carets))
    }

    /// Paste with several carets (`CaretClipboard.pieces`), as one undo step.
    func pasteAtCarets(_ carets: CaretSet) {
        guard let clipboard = caretPasteboard.string(forType: .string) else {
            return
        }
        applyCaretEdit(CaretEditing.insert(CaretClipboard.pieces(of: clipboard, caretCount: carets.count), at: carets))
    }

    /// Moves every caret by `motion` (`extending`: its head only, ⇧).
    func moveCarets(_ motion: CaretMotion, extending: Bool) {
        guard let text = textStorage?.mutableString else {
            return
        }
        let moved = caretSet.map { caret in
            motion.moved(caret, extending: extending, in: text) { offset, down in
                verticalOffset(from: offset, down: down)
            }
        }
        setCarets(moved)
    }

    /// Applies `edit`'s replacements as ONE undoable change (like typing: through `shouldChangeText` /
    /// `didChangeText`, so the buffer gets dirty and the highlighter sees the edit), then shows its carets. A read-only
    /// editor, or no edit, changes nothing.
    @discardableResult
    func applyCaretEdit(_ edit: CaretEdit?) -> Bool {
        guard let edit, isEditable, let storage = textStorage else {
            return false
        }
        let ranges = edit.replacements.map { NSValue(range: $0.range) }
        guard shouldChangeText(inRanges: ranges, replacementStrings: edit.replacements.map(\.replacement)) else {
            return false
        }
        let wasApplying = isApplyingCarets
        isApplyingCarets = true
        breakUndoCoalescing()
        for replacement in edit.replacements.reversed() {
            storage.replaceCharacters(in: replacement.range, with: replacement.replacement)
        }
        didChangeText()
        breakUndoCoalescing()
        isApplyingCarets = wasApplying
        setCarets(edit.carets)
        return true
    }

    /// The caret move a key command makes, and whether it extends the selections (⇧).
    private static func caretMotion(for selector: Selector) -> (CaretMotion, Bool)? {
        switch selector {
        case #selector(moveLeft(_:)), #selector(moveBackward(_:)): (.left, false)
        case #selector(moveRight(_:)), #selector(moveForward(_:)): (.right, false)
        case #selector(moveUp(_:)): (.up, false)
        case #selector(moveDown(_:)): (.down, false)
        case #selector(moveWordLeft(_:)), #selector(moveWordBackward(_:)): (.wordLeft, false)
        case #selector(moveWordRight(_:)), #selector(moveWordForward(_:)): (.wordRight, false)
        case #selector(moveToLeftEndOfLine(_:)), #selector(moveToBeginningOfLine(_:)): (.lineStart, false)
        case #selector(moveToRightEndOfLine(_:)), #selector(moveToEndOfLine(_:)): (.lineEnd, false)
        case #selector(moveLeftAndModifySelection(_:)), #selector(moveBackwardAndModifySelection(_:)): (.left, true)
        case #selector(moveRightAndModifySelection(_:)), #selector(moveForwardAndModifySelection(_:)): (.right, true)
        case #selector(moveUpAndModifySelection(_:)): (.up, true)
        case #selector(moveDownAndModifySelection(_:)): (.down, true)
        case #selector(moveWordLeftAndModifySelection(_:)), #selector(moveWordBackwardAndModifySelection(_:)):
            (.wordLeft, true)
        case #selector(moveWordRightAndModifySelection(_:)), #selector(moveWordForwardAndModifySelection(_:)):
            (.wordRight, true)
        case #selector(moveToLeftEndOfLineAndModifySelection(_:)),
             #selector(moveToBeginningOfLineAndModifySelection(_:)): (.lineStart, true)
        case #selector(moveToRightEndOfLineAndModifySelection(_:)), #selector(moveToEndOfLineAndModifySelection(_:)):
            (.lineEnd, true)
        default: nil
        }
    }
}
