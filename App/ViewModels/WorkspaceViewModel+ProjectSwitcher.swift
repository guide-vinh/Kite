import Foundation

/// The project quick switcher in a workspace: the card it replaces and the window context it opens in.
extension WorkspaceViewModel {
    /// Closes every card of this window (the project switcher takes their place); each gives the keyboard back.
    func dismissPopupCards() {
        searchEverywhere.dismiss()
        quickOpen.dismiss()
        goToLine.dismiss()
        findPopup.dismiss()
    }

    /// This window as the place the project switcher opens in.
    func projectSwitcherContext(presenter: any ProjectPresenting) -> ProjectSwitcherContext {
        ProjectSwitcherContext(
            projectURL: project.url, errors: errors, presenter: presenter,
            closeOtherCards: { [weak self] in self?.dismissPopupCards() }
        )
    }
}
