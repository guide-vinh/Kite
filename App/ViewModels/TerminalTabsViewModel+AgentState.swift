import CoreKit
import Foundation
import TerminalKit

/// Each tab's agent state (step 50 A3) and the background notifications it drives (W4), from one path for both
/// engines: `TerminalSession.onAgentSignal`, `onBell`, `onUserInput`, `onShellCommand` and `onExit`.
///
/// A tab is **seen** when it is in view (`bellVisibility(of:) == .inView`, the bell's rule) while Kite is the active
/// app. A bell, an OSC 9 / 777 notification or the end of a command that ran at least the long-command threshold, in
/// a tab not seen, makes the tab need the user and reports it to the notification centre; in a seen tab it does
/// nothing here. Needing the user clears when the tab is seen (`noteViewedTabSeen`, from `updateViewedTab()` and
/// Kite's activation) or the user types in it. Working follows OSC 9;4 and ends on 9;4 remove, the command's or the
/// shell's end, or `Timing.terminalAgentWorkingStale` without output.
extension TerminalTabsViewModel {
    /// Wires `session` into `tab`'s agent state; chains the callbacks set before. Ignored once the tab shows another
    /// session (a restart).
    func wireAgentState(of session: any TerminalSession, in tab: TerminalTab) {
        let sessionID = session.id
        let current: @MainActor () -> TerminalTab? = { [weak tab] in tab?.session?.id == sessionID ? tab : nil }
        session.onAgentSignal = { [weak self] signal in
            guard let self, let tab = current() else { return }
            receive(signal, in: tab)
        }
        let bell = session.onBell
        session.onBell = { [weak self] in
            bell?()
            guard let self, let tab = current() else { return }
            raiseAttention(.bell, in: tab)
        }
        let input = session.onUserInput
        session.onUserInput = { [weak self] in
            input?()
            guard let self, let tab = current(), tab.agentTracker.needsAttention else { return }
            tab.updateAgent(now: agentHooks.clock()) { $0.clearAttention() }
            agentHooks.attention?.refreshBadge()
        }
        wireAgentEnd(of: session, current: current)
    }

    /// Reports to `center` from now on (the composition root; tests).
    func connectAttention(_ center: TerminalAttentionCenter) {
        agentHooks.attention = center
        center.register(self)
    }

    /// The tabs that need the user (the Dock badge's count).
    var tabsNeedingAttention: Int {
        tabs.count(where: { $0.agentState == .needsAttention })
    }

    /// Kite became active: the tabs in view are seen now.
    func appDidBecomeActive() {
        noteViewedTabSeen()
    }

    /// The tabs in view are seen, if Kite is active: they no longer need the user, and their notifications go.
    func noteViewedTabSeen() {
        guard agentHooks.isAppActive else {
            return
        }
        for tab in tabs where viewedTabIDs.contains(tab.id) {
            agentHooks.attention?.tabSeen(tab.id)
            guard tab.agentTracker.needsAttention else { continue }
            tab.updateAgent(now: agentHooks.clock()) { $0.clearAttention() }
            agentHooks.attention?.refreshBadge()
        }
    }

    /// The user went to tab `id` on purpose (a notification, the sessions board or its menu bar panel, Next Session
    /// That Needs You, the dashboard's Jump to Session; `TerminalNotificationRouter`): it is looked at now, also when it
    /// counted as in view already. Its bell mark goes, it no longer needs the user and its notifications go. Only a
    /// tab coming into view lost them before (`updateViewedTab`), so a tab in view all along (its window behind another
    /// of the same size still counts as on screen; Reduce Motion marks a bell there "Bell rang") kept "Needs you" on
    /// the board and the menu bar after the jump, and Next Session That Needs You went back to it (ATTENTION F1).
    func noteLookedAt(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else {
            return
        }
        tab.clearBellMark()
        agentHooks.attention?.tabSeen(id)
        if tab.agentTracker.needsAttention {
            tab.updateAgent(now: agentHooks.clock()) { $0.clearAttention() }
        }
        agentHooks.attention?.refreshBadge()
    }

    func isSeen(_ tab: TerminalTab) -> Bool {
        agentHooks.isAppActive && bellVisibility(of: tab.id) == .inView
    }

    // MARK: Private

    private func wireAgentEnd(of session: any TerminalSession, current: @escaping @MainActor () -> TerminalTab?) {
        let command = session.onShellCommand
        session.onShellCommand = { [weak self] finished in
            command?(finished)
            guard let self, let tab = current() else { return }
            tab.updateAgent(now: agentHooks.clock()) { $0.agentEnded() }
            noteFinished(finished, in: tab)
        }
        let exit = session.onExit
        session.onExit = { [weak self] status in
            exit?(status)
            guard let self else { return }
            current()?.updateAgent(now: agentHooks.clock()) { $0.agentEnded() }
        }
    }

    private func receive(_ signal: TerminalAgentSignal, in tab: TerminalTab) {
        let now = agentHooks.clock()
        switch signal {
        case let .progress(report):
            tab.updateAgent(now: now) { $0.receive(report, now: now) }
            scheduleStaleCheck(for: tab)
        case let .attention(message):
            raiseAttention(.message(message), in: tab)
        case .output:
            tab.lastOutputAt = now
            tab.outputWatch.noteOutput()
            if tab.agentTracker.isWorking {
                tab.updateAgent(now: now) { $0.noteOutput(now: now) }
            }
        }
    }

    private func raiseAttention(_ event: TerminalAttentionEvent, in tab: TerminalTab) {
        guard !isSeen(tab) else {
            return
        }
        tab.updateAgent(now: agentHooks.clock()) { $0.raiseAttention() }
        agentHooks.attention?.report(event, tab: tab.id, project: projectRoot, tabTitle: tab.displayTitle)
        agentHooks.attention?.refreshBadge()
    }

    /// A finished command that ran at least the threshold asks for the user (shell integration only: without it no
    /// command is reported).
    private func noteFinished(_ command: ShellCommand, in tab: TerminalTab) {
        guard let attention = agentHooks.attention, let finishedAt = command.finishedAt,
              let exitStatus = command.exitStatus
        else {
            return
        }
        let seconds = finishedAt.timeIntervalSince(command.startedAt)
        guard seconds >= Double(attention.longCommandThreshold.components.seconds) else {
            return
        }
        raiseAttention(.commandFinished(exitStatus: exitStatus, seconds: Int(seconds)), in: tab)
    }

    /// One pending check per tab: at the stale deadline the working state ends unless output came meanwhile, in which
    /// case the check is scheduled again for the new deadline.
    private func scheduleStaleCheck(for tab: TerminalTab) {
        guard !agentHooks.staleChecks.contains(tab.id), let deadline = tab.agentTracker.staleDeadline else {
            return
        }
        agentHooks.staleChecks.insert(tab.id)
        let delay = agentHooks.clock().duration(to: deadline)
        agentHooks.schedule(delay) { [weak self, weak tab] in
            guard let self, let tab else { return }
            agentHooks.staleChecks.remove(tab.id)
            let now = agentHooks.clock()
            tab.updateAgent(now: now) { _ = $0.expire(now: now) }
            scheduleStaleCheck(for: tab)
        }
    }
}
