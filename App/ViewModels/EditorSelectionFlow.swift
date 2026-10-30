import Foundation

/// The one path from a selection (file tree or Changes list) to the main area, and the unsaved-changes question
/// asked before a dirty document is left (another file selected, the window closing, the app quitting).
@MainActor
final class EditorSelectionFlow {
    private let editor: EditorViewModel
    private let detail: FileDetailViewModel
    private let prompter: UnsavedChangesPrompter

    init(editor: EditorViewModel, detail: FileDetailViewModel, prompter: UnsavedChangesPrompter) {
        self.editor = editor
        self.detail = detail
        self.prompter = prompter
    }

    /// Shows `url` in the main area: the editor for a text file, Get Info (with a notice where relevant) otherwise,
    /// the project summary for `nil`. When the open document is dirty and `url` is another file, asks first.
    /// Returns `false` when the user cancelled (the document stays open) or saving failed.
    func open(_ url: URL?) async -> Bool {
        if !editor.isOpen(url) {
            guard await confirmLeaving(.switchFile) else {
                return false
            }
        }
        let showsInfo = await editor.open(url)
        await detail.show(showsInfo ? url : nil)
        return true
    }

    /// Asks Save / Don't Save / Cancel when the open document is dirty. Returns whether leaving it may go on:
    /// Save → after a successful save; Don't Save → yes (the changes are dropped with the document);
    /// Cancel → no. A clean document never asks.
    func confirmLeaving(_ reason: UnsavedChangesPrompt.Reason) async -> Bool {
        guard editor.isDirty, let fileName = editor.fileName else {
            return true
        }
        switch await prompter.ask(fileName: fileName, reason: reason) {
        case .save:
            return await editor.save()
        case .dontSave:
            return true
        case .cancel:
            return false
        }
    }
}
