import Foundation

/// How keyboard moves into a tool window yield to the window's cards (brief 33, ADR 0037).
/// - A user action that moves the keyboard there (a tool window key, Maximize Terminal, ⌘T, Open Terminal Here) is an
///   opener: it closes every card first. While git runs (a branch switch or a stash, whose card must stay) it waits in
///   `focusMoves` and runs when git ends, the last one asked winning (UX1-18); if git ended on a card the user must
///   read (a refusal, an error, the stash question), or while another project of the window is shown, the waiting
///   move is dropped (review A M2: a hidden project's views must never take the keyboard).
/// - A terminal tab that becomes visible on its own (the first tab, a closed tab's neighbour, a restarted session)
///   does not take the keyboard while a card is open (`hasOpenCard`), nor when a project switch gives the keyboard
///   back to another part of the project (`focusMemory`, UX1-02).
extension WorkspaceViewModel {
    /// Closes every card so a tool window can take the keyboard; `false` (nothing closed) while git runs.
    func makeRoomForToolWindowFocus() -> Bool {
        guard !branchPopup.isRunning else { return false }
        dismissProjectSwitcher?()
        dismissPopupCards()
        return true
    }

    /// Runs `move` (an opener that moves the keyboard into a tool window) once the cards made room: now, or when the
    /// running git command ends (`focusMoves`).
    func performToolWindowFocusMove(_ move: @escaping @MainActor () -> Void) {
        focusMoves.perform { [weak self] in
            guard self?.makeRoomForToolWindowFocus() == true else { return }
            move()
        }
    }

    /// Whether a card of this window is open (the project switcher included).
    var hasOpenCard: Bool {
        searchEverywhere.isPresented || quickOpen.isPresented || goToLine.isPresented || findPopup.isPresented
            || branchPopup.isPresented || hasGitConfirmationCard || commandHistory.isPresented
            || isProjectSwitcherPresented?() == true
    }

    /// Whether ⌘W from outside the terminal and the editor may close this workspace's active editor tab: `keyWindow`
    /// (the identity of `NSApp.keyWindow`) is this workspace's own window, so not Settings, a sheet or a popover, and
    /// no card is open over it.
    func isFrontForCloseCommand(keyWindow: ObjectIdentifier?) -> Bool {
        guard let keyWindow, hostsWindow?(keyWindow) == true else {
            return false
        }
        return !hasOpenCard
    }

    /// Whether the discard or the amend card is open: the cards that sit over the editor's "No file open" text, which
    /// makes way for them (step 37 item 2, `WorkspaceMainView`).
    var hasGitConfirmationCard: Bool {
        changes.discardRequest != nil || commit.amendCard != nil
    }

    /// Whether the editor's "No file open" state makes way: under the discard and amend cards, and under the Command
    /// History card, which covers most of it and left one letter of its last hint peeking out at its right edge
    /// (brief 49 fix round 2, R2); likewise under the project switcher, Search Everywhere, Quick Open and the branch
    /// popup, whose cards left a sliver of a hint ("lder", "ywhere") beside their edge (POL1, ADR 2026-11-24).
    var hidesEditorEmptyState: Bool {
        hasGitConfirmationCard || commandHistory.isPresented || searchEverywhere.isPresented || quickOpen.isPresented
            || branchPopup.isPresented || isProjectSwitcherPresented?() == true
    }

    /// Wires the terminal and the waiting focus moves to the rules above (called once from `init`, with the tool
    /// windows).
    func connectCardYield() {
        focusMoves.isBlocked = { [weak self] in
            self?.branchPopup.isRunning ?? false
        }
        focusMoves.mayRun = { [weak self] in
            guard let self else { return false }
            // Review A M2: not in a hidden project, whose invisible views would take the keys typed in the shown one.
            return !branchPopup.isPresented && focusMemory.isShown
        }
        terminal.makeRoomForUserTab = { [weak self] in
            self?.makeRoomForToolWindowFocus() ?? true
        }
        terminal.deferUserTab = { [weak self] retry in
            self?.focusMoves.enqueue(retry)
        }
        terminal.mayTakeFocusOnShow = { [weak self] in
            guard let self else { return true }
            return !hasOpenCard && !focusMemory.blocksTerminalSelfFocus // UX1-02: not over a kept focus owner.
        }
    }
}
