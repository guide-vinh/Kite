import Foundation

/// Terminal tabs in the editor strip (TERMTAB, ADR 2026-12-03): each shows a terminal of the workspace's panel
/// (`EditorTab.terminal`), next to file and diff tabs. The workspace adds one when a terminal moves (or opens, or is
/// restored) into the editor area and removes it when the terminal moves back or closes
/// (`WorkspaceViewModel+TerminalTabs`). Closing the tab closes its terminal the panel's way (`onCloseTerminal`:
/// Terminate / Cancel when a program runs); Close Others and Close Tabs to the Right leave terminal tabs open, so a
/// bulk action never ends a running program.
extension EditorTabsViewModel {
    /// The tab showing terminal `id`, if any.
    func tab(forTerminal id: UUID) -> EditorTab? {
        tabs.first { $0.terminal?.id == id }
    }

    /// Whether the active tab is a terminal whose view has the keyboard (`focusedTerminalID` from the terminal panel):
    /// Show Next / Previous Tab are enabled then, as in an editor.
    func isTerminalFocused(focusedTerminalID: UUID?) -> Bool {
        guard let focusedTerminalID else {
            return false
        }
        return activeTab?.terminal?.id == focusedTerminalID
    }

    /// Adds a tab for `terminal` (once): at `slot` when given (a drop, or a restore that remembers where it was),
    /// else after the active tab when it is activated with the keyboard in it (`activate`), or at the end of the strip.
    /// With `pane` (a drop on a pane's strip, SPLIT) `slot` counts in that pane's strip and the tab goes there;
    /// otherwise `slot` counts in the whole strip and the tab goes to the focused pane.
    func insertTerminal(
        _ terminal: TerminalTab, activate: Bool, atSlot slot: Int? = nil, pane: EditorPane? = nil
    ) async {
        if let existing = tab(forTerminal: terminal.id) {
            if activate {
                await selectFromStrip(existing.id)
            }
            return
        }
        let tab = EditorTab(
            url: terminal.workingDirectory ?? project, isPreview: false, editor: makeEditor(), terminal: terminal
        )
        if let slot {
            let index = pane.map { panes.orderIndex(forSlot: slot, in: $0, order: tabs.map(\.id), moving: nil) }
            insert(tab, atSlot: index ?? slot, pane: pane ?? panes.focusedPane)
            if activate {
                await selectFromStrip(tab.id)
            }
        } else if activate {
            insert(tab)
            await selectFromStrip(tab.id)
        } else {
            adopt(tab)
            append([tab])
        }
    }

    /// Removes terminal `id`'s tab (moved back to the panel, or closed); the strip activates its neighbour.
    func removeTerminal(_ id: UUID) async {
        guard let tab = tab(forTerminal: id) else {
            return
        }
        await remove([tab])
    }

    /// Asks the active terminal tab's view to take the keyboard (the focused pane's area answers
    /// `terminalFocusRequest`).
    func requestTerminalFocus() {
        if let id = activeTab?.terminal?.id {
            onTerminalFocusRequest?(id) // That terminal holds the move claim now (FOCUSRACE).
        }
        terminalFocusRequest = EditorTerminalFocusRequest(
            count: terminalFocusRequest.count + 1, pane: panes.focusedPane
        )
    }
}
