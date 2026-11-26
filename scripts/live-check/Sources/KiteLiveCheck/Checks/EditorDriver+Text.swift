import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// The code editor of a project window: its text area ("Editor"), caret, typing, undo and laid-out frames.
extension EditorDriver {
    func editor(in project: String) -> AXElement? {
        guard let window = projectWindow(project) else { return nil }
        return EditorAX.first(under: window) { $0.role == kAXTextAreaRole && $0.label == EditorLabels.editorTextArea }
    }

    func requireEditor(in project: String) throws -> AXElement {
        guard let editor = editor(in: project)
        else { throw EditorCheckError.notFound("editor text area of \(project)") }
        return editor
    }

    /// The editor's whole text (`AXValue`).
    func text(in project: String) throws -> String {
        guard let text = try requireEditor(in: project).valueText else {
            throw EditorCheckError.notFound("editor text of \(project)")
        }
        return text
    }

    /// Opens `file` and waits until the editor shows `expected` (the fixture text).
    func openEditor(_ file: String, in project: String, expecting expected: String) async throws {
        try await openFile(file, in: project)
        guard try await Waiter.until(timeout: EditorTiming.fileOpenWait, { editor(in: project)?.valueText == expected })
        else { throw EditorCheckError.timedOut("editor showing the fixture text of \(file)") }
    }

    /// Makes the editor the key view and puts the caret (or a selection) at UTF-16 `offset`.
    func placeCaret(_ offset: Int, length: Int = 0, in project: String) throws {
        let editor = try requireEditor(in: project)
        try gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: editor)
        guard let value = EditorAX.rangeValue(NSRange(location: offset, length: length)) else {
            throw EditorCheckError.notFound("a range value for \(offset)")
        }
        try gate.setAttribute(kAXSelectedTextRangeAttribute, to: value, on: editor)
    }

    func caret(in project: String) throws -> NSRange? {
        try EditorAX.selectedRange(requireEditor(in: project))
    }

    /// Types `typed` as key events and waits until the editor's text satisfies `done`.
    func type(_ typed: String, in project: String, until done: (String) -> Bool) async throws -> Bool {
        try await gate.type(typed)
        let reached = try await waitForText(in: project, done)
        try await Waiter.pause(Timing.settleAfterInput) // Let a second change of the same key (auto-close) land.
        return reached
    }

    func waitForText(in project: String, _ condition: (String) -> Bool) async throws -> Bool {
        try await Waiter.until(timeout: EditorTiming.uiWait) {
            guard let text = editor(in: project)?.valueText else { return false }
            return condition(text)
        }
    }

    /// One Edit > Undo by its key (⌘Z in both keymaps; read from the menu, "Undo Typing" and such).
    func undo() async throws {
        guard let item = EditorAX.menuItem(in: EditorLabels.editMenu, titlePrefix: EditorLabels.undo, app: app),
              let stroke = EditorAX.keyStroke(of: item)
        else { throw EditorCheckError.notFound("Edit > Undo and its key") }
        try await gate.send(stroke)
    }

    /// Presses Undo until the editor shows `original` again; the number of presses, or `nil` if the bound
    /// (`EditorLimits.maxUndoPresses`) was reached first.
    func undoUntil(_ original: String, in project: String) async throws -> Int? {
        for presses in 0 ... EditorLimits.maxUndoPresses {
            if try text(in: project) == original {
                return presses
            }
            guard presses < EditorLimits.maxUndoPresses else { break }
            try await undo()
            try await Waiter.pause(Timing.settleAfterInput)
        }
        return nil
    }

    /// The laid-out frame of line `index` of the editor's text.
    func lineFrame(_ index: Int, in project: String) throws -> CGRect? {
        let editor = try requireEditor(in: project)
        guard let text = editor.valueText,
              let range = EditorTextLines.range(ofLine: index, in: text) else { return nil }
        return EditorAX.bounds(of: range, in: editor)
    }

    /// The frame of the UTF-16 range in the editor.
    func frame(of range: NSRange, in project: String) throws -> CGRect? {
        try EditorAX.bounds(of: range, in: requireEditor(in: project))
    }

    /// The line-number column ("Line numbers") of the project's editor.
    func gutterFrame(in project: String) throws -> CGRect {
        let window = try requireWindow(project)
        guard let gutter = EditorAX.named(EditorLabels.lineNumbers, under: window), let frame = EditorAX.frame(gutter)
        else { throw EditorCheckError.notFound("line-number column of \(project)") }
        return frame
    }

    /// The focused element of the copy is the project's editor.
    func editorHasFocus(in project: String) -> Bool {
        guard let focused = app.focusedElement else { return false }
        return focused.role == kAXTextAreaRole && focused.label == EditorLabels.editorTextArea
            && projectWindow(project) != nil
    }
}
