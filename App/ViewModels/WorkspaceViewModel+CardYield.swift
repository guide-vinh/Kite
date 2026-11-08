import Foundation

/// How keyboard moves into a tool window yield to the window's cards (brief 33, ADR 0037).
/// - A user action that moves the keyboard there (a tool window key, ⌘T, Open Terminal Here) is an opener: it closes
///   every card first, and while git runs it does nothing (`makeRoomForToolWindowFocus()`).
/// - A terminal tab that becomes visible on its own (the first tab, a closed tab's neighbour, a restarted session)
///   does not take the keyboard while a card is open (`hasOpenCard`).
extension WorkspaceViewModel {
    /// Closes every card so a tool window can take the keyboard; `false` (nothing closed) while git runs.
    func makeRoomForToolWindowFocus() -> Bool {
        guard !branchPopup.isRunning else { return false }
        dismissProjectSwitcher?()
        dismissPopupCards()
        return true
    }

    /// Whether a card of this window is open (the project switcher included).
    var hasOpenCard: Bool {
        searchEverywhere.isPresented || quickOpen.isPresented || goToLine.isPresented || findPopup.isPresented
            || branchPopup.isPresented || hasGitConfirmationCard
            || isProjectSwitcherPresented?() == true
    }

    /// Whether the discard or the amend card is open: the cards that sit over the editor's "No file open" text, which
    /// makes way for them (step 37 item 2, `WorkspaceMainView`).
    var hasGitConfirmationCard: Bool {
        changes.discardCard != nil || commit.amendCard != nil
    }

    /// Wires the terminal to the rules above (called once from `init`, with the tool windows).
    func connectCardYield() {
        terminal.makeRoomForUserTab = { [weak self] in
            self?.makeRoomForToolWindowFocus() ?? true
        }
        terminal.mayTakeFocusOnShow = { [weak self] in
            !(self?.hasOpenCard ?? false)
        }
    }
}
