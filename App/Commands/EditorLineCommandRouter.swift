import EditorKit

/// Decides whether Replace…, Go to Line… and the line actions are enabled: only while the active tab's editor has
/// keyboard focus (its find bar included), so their keys reach the terminal or the tree everywhere else. Editing
/// actions also need a writable document, and Toggle Line Comment a language with a line comment.
enum EditorLineCommandRouter {
    /// Go to Line…: a focused editor showing a document.
    static func canGoToLine(editorFocused: Bool, document: EditorDocument?) -> Bool {
        editorFocused && document != nil
    }

    /// Replace…, Duplicate, Delete Line, Move Line Up / Down: a focused editor with a writable document.
    static func canEdit(editorFocused: Bool, document: EditorDocument?) -> Bool {
        guard editorFocused, let document else {
            return false
        }
        return !document.isReadOnly
    }

    /// `action` on the focused editor: Toggle Line Comment also needs a language with a line comment.
    static func canPerform(_ action: EditorLineAction, editorFocused: Bool, document: EditorDocument?) -> Bool {
        guard canEdit(editorFocused: editorFocused, document: document) else {
            return false
        }
        return action != .toggleComment || document?.language.lineCommentPrefix != nil
    }
}
