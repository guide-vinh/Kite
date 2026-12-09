import Foundation

/// The project quick switcher in a workspace: the card it replaces and the window context it opens in.
extension WorkspaceViewModel {
    /// Closes every card of this window (the project switcher takes their place); each gives the keyboard back. A
    /// pending discard is cancelled: nothing is discarded.
    func dismissPopupCards() {
        changes.cancelDiscard()
        commit.cancelAmend()
        branchPopup.yieldToOtherCard()
        searchEverywhere.dismiss()
        quickOpen.dismiss()
        goToLine.dismiss()
        findPopup.dismiss()
        commandHistory.dismiss()
    }

    /// The discard or the amend card is about to ask: closes every other card, or says no while git runs.
    func makeRoomForDiscardCard() -> Bool {
        guard !branchPopup.isRunning else { return false }
        toolWindows.restoreLayout(restoringFocus: false) // The cards belong to the Changes list and the editor.
        dismissProjectSwitcher?()
        dismissPopupCards()
        return true
    }

    /// Git > Commit…: shows Changes, closes the cards and focuses the message field.
    func showCommitField() {
        guard !branchPopup.isRunning else { return }
        dismissProjectSwitcher?()
        dismissPopupCards()
        toolWindows.show(.changes)
        commit.requestFocus()
    }

    /// This window as the place the project switcher opens in.
    func projectSwitcherContext(presenter: any ProjectPresenting) -> ProjectSwitcherContext {
        ProjectSwitcherContext(
            projectURL: project.url, errors: errors, presenter: presenter,
            closeOtherCards: { [weak self] in self?.dismissPopupCards() }
        )
    }
}
