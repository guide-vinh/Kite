import CoreKit
import Foundation
import TerminalUI

/// Secure input at password prompts (FR-TERM-88, KX-SKE): while the focused tab's pty has echo off in canonical mode
/// (`TerminalSession.isAtSecretPrompt`, both engines), the panel requests secure input from the app-wide
/// `TerminalSecureInputCoordinator` (TerminalUI), which turns it on while that terminal is in the key window of the
/// active app and the panel's `KiteTerminalHost` allows it (the Settings switch).
///
/// The pty is read only for the focused tab, and only when something may have changed it: a focus change, the tab's
/// output or the user's typing (after `Timing.terminalSecretPromptCheckDelay`, so a burst is read once), and while at
/// a prompt every `Timing.terminalSecretPromptPollInterval`. Nothing is read while the setting is off
/// (`host.securesPasswordPrompts`).
extension TerminalTabsViewModel {
    /// Reports to `coordinator` from now on (the composition root; tests).
    func connectSecureInput(_ coordinator: TerminalSecureInputCoordinator) {
        secretPromptWatch.coordinator = coordinator
    }

    /// Whether tab `id`'s pill shows the lock: secure input is on for its password prompt now.
    func showsSecureInput(tabID id: UUID) -> Bool {
        secretPromptWatch.coordinator?.securedTabID == id
    }

    /// Checks the focused tab again after `session`'s output, typing and exit; chains the callbacks set before.
    /// Ignored once the tab shows another session (a restart).
    func wireSecretPrompt(of session: any TerminalSession, in tab: TerminalTab) {
        let sessionID = session.id
        let isCurrent: @MainActor () -> Bool = { [weak self, weak tab] in
            guard let self, let tab else { return false }
            return tab.session?.id == sessionID && tab.id == focusedTabID
        }
        let input = session.onUserInput
        session.onUserInput = { [weak self] in
            input?()
            if isCurrent() {
                self?.scheduleSecretPromptCheck(after: Timing.terminalSecretPromptCheckDelay)
            }
        }
        let signal = session.onAgentSignal
        session.onAgentSignal = { [weak self] received in
            signal?(received)
            if received == .output, isCurrent() {
                self?.scheduleSecretPromptCheck(after: Timing.terminalSecretPromptCheckDelay)
            }
        }
        let exit = session.onExit
        session.onExit = { [weak self] status in
            exit?(status)
            self?.checkSecretPromptNow()
        }
    }

    /// The focus moved, a tab closed or its shell ended: the focused tab is checked at once.
    func checkSecretPromptNow() {
        secretPromptWatch.check?.cancel()
        secretPromptWatch.check = nil
        checkSecretPrompt()
    }

    /// Reads the focused tab's pty after `delay`, replacing a check still pending. Not while the setting is off and
    /// nothing is requested.
    func scheduleSecretPromptCheck(after delay: Duration) {
        let watch = secretPromptWatch
        guard watch.coordinator != nil, host.securesPasswordPrompts || watch.requestedTabID != nil else {
            return
        }
        watch.check?.cancel()
        watch.check = Task { [weak self] in
            do {
                try await Task.sleep(for: delay)
            } catch {
                return // Cancelled: a newer check replaced this one.
            }
            self?.checkSecretPrompt()
        }
    }

    /// Requests secure input for the focused tab while it is at a password prompt (and polls it then); withdraws the
    /// request of a tab that no longer is, or no longer has the focus.
    private func checkSecretPrompt() {
        let watch = secretPromptWatch
        guard let coordinator = watch.coordinator else {
            return
        }
        let tab = isClosed ? nil : focusedTab
        let isAtPrompt = host.securesPasswordPrompts && tab?.session?.isAtSecretPrompt == true
        if let requested = watch.requestedTabID, requested != tab?.id || !isAtPrompt {
            watch.requestedTabID = nil
            coordinator.withdraw(tab: requested)
        }
        guard isAtPrompt, let tab, let view = tab.hostedView else {
            return
        }
        if watch.requestedTabID != tab.id {
            watch.requestedTabID = tab.id
            coordinator.request(tab: tab.id, policy: host) { [weak view, weak watch] in
                guard let view, let watch else { return false }
                return watch.isInKeyWindow(view)
            }
        }
        scheduleSecretPromptCheck(after: Timing.terminalSecretPromptPollInterval)
    }
}
