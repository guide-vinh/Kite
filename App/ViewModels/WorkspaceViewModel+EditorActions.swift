import EditorKit
import Foundation

/// Go to Line and Recent Files in a workspace: showing their cards and acting on the window's active editor tab.
extension WorkspaceViewModel {
    /// Go to Line…: the card for the active tab's file; nothing without an open document.
    func showGoToLine() {
        guard let buffer = editorTabs.activeEditor?.document?.buffer, !branchPopup.isRunning else {
            return
        }
        toolWindows.restoreLayout(restoringFocus: false) // It moves the editor's caret: the editor must be shown.
        changes.cancelDiscard()
        commit.cancelAmend()
        branchPopup.yieldToOtherCard()
        dismissProjectSwitcher?()
        commandHistory.dismiss()
        searchEverywhere.dismiss()
        quickOpen.dismiss()
        findPopup.dismiss()
        goToLine.present(lineCount: buffer.lineCount)
    }

    /// Recent Files: the Quick Open card listing the open tabs, the previous tab first.
    func showRecentFiles() {
        guard !branchPopup.isRunning else { return }
        changes.cancelDiscard()
        commit.cancelAmend()
        branchPopup.yieldToOtherCard()
        dismissProjectSwitcher?()
        commandHistory.dismiss()
        goToLine.dismiss()
        searchEverywhere.dismiss()
        findPopup.dismiss()
        quickOpen.present(.recentFiles)
    }

    /// Wires Go to Line and Recent Files to the editor tabs (called once from `init`).
    func connectEditorActions() {
        goToLine.onGoTo = { [weak self] target in
            self?.editorTabs.activeEditor?.document?.buffer.goTo(line: target.line, column: target.column)
        }
        goToLine.onCancel = { [weak self] in
            self?.editorTabs.focusActiveEditor()
        }
        quickOpen.recentFiles = { [weak self] in
            self?.editorTabs.recentFiles ?? []
        }
        quickOpen.onOpenRecentFile = { [weak self] url in
            self?.openRecentFile(url)
        }
    }

    /// Activates `url`'s tab like a selection (the tree follows) and gives its editor keyboard focus.
    @discardableResult
    func openRecentFile(_ url: URL) -> Task<Void, Never> {
        let selecting = select(url)
        return Task { [weak self] in
            await selecting.value
            self?.editorTabs.focusActiveEditor()
        }
    }
}
