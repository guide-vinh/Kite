import CoreKit
import Foundation
import TerminalUI

/// Command blocks of the focused terminal (brief 49 Peer 4, FR-TERM-22/23/27): Previous / Next Prompt, Clear Terminal
/// and the last command's output act on the tab whose terminal view has keyboard focus, never on a tab behind another
/// view. The sessions do the work; nothing is sent to a shell.
extension TerminalTabsViewModel {
    /// The tab whose terminal view (or a descendant) is the window's first responder.
    var focusedTab: TerminalTab? {
        guard let focusedTabID else {
            return nil
        }
        return tabs.first { $0.id == focusedTabID }
    }

    /// What the menu's command-block items can do now (observable: focus and the tab's integration status).
    var commandBlockAvailability: TerminalCommandBlockAvailability {
        guard let tab = focusedTab, tab.session != nil else {
            return .noFocus
        }
        return tab.shellIntegrationStatus == .active ? .available : .needsShellIntegration
    }

    /// ⌘↑ / ⌘↓: the focused terminal scrolls to the previous / next prompt; `false` when it did not move (no marks,
    /// no prompt that way, or no focused terminal).
    @discardableResult
    func jumpToPrompt(_ direction: TerminalPromptDirection) -> Bool {
        focusedTab?.surface.perform(.jumpToPrompt(direction)) ?? false
    }

    /// ⌘K: the focused terminal's scrollback and screen are cleared; its prompt line stays.
    func clearFocusedTerminal() {
        focusedTab?.surface.perform(.clear)
    }

    /// ⌥⌘C, Copy Clean (step 50 A11): the focused terminal's selection, cleaned, on the pasteboard; `false` when it has
    /// no selection (or no terminal has focus). The terminal keeps the keyboard focus.
    @discardableResult
    func copyCleanFocusedTerminal() -> Bool {
        focusedTab?.surface.perform(.copyClean) ?? false
    }

    /// Selects the focused terminal's last command output; `false` when there is none.
    @discardableResult
    func selectLastCommandOutput() -> Bool {
        focusedTab?.surface.perform(.selectLastCommandOutput) ?? false
    }

    /// The focused terminal's last command output (`TerminalSession.lastCommandOutput()`).
    func lastCommandOutput() -> String? {
        focusedTab?.session?.lastCommandOutput()
    }

    /// Keeps `tab.shellIntegrationStatus` in step with `session`, after any callback already set (the command
    /// history's recorder), which still runs first.
    func wireShellIntegrationStatus(of session: any TerminalSession, in tab: TerminalTab) {
        let sessionID = session.id
        let previous = session.onShellIntegrationStatusChange
        session.onShellIntegrationStatusChange = { [weak tab] status in
            previous?(status)
            tab?.noteShellIntegration(status, sessionID: sessionID)
        }
    }
}
