import CoreKit
import Foundation

/// Asking before ending sessions that run something other than their idle shell (like Terminal.app).
///
/// Tabs without a running shell (failed or exited) close without probing. A running tab's session is probed off the
/// main actor: what closing would end (`ShellJobReporting.closingActivity()`: the foreground job, else the shell's
/// background, stopped or waited-for jobs; FIXBASICS), else `foregroundActivity()`; only a `.running` answer asks
/// Terminate / Cancel.
extension TerminalTabsViewModel {
    /// `true` while any tab has a live shell (it may be idle; `busyTabs()` tells).
    var hasRunningSessions: Bool {
        tabs.contains(where: \.isRunning)
    }

    /// The running tabs (all, or those in `ids`) whose shell runs something besides itself, in tab order.
    func busyTabs(_ ids: [UUID]? = nil) async -> [TerminalBusyTab] {
        let candidates = tabs.filter { tab in
            tab.isRunning && (ids?.contains(tab.id) ?? true)
        }
        var busy: [TerminalBusyTab] = []
        for tab in candidates {
            guard let session = tab.session,
                  case let .running(names, includesClaude, includesCodex) = await Self.closingActivity(of: session)
            else {
                continue
            }
            let entry = TerminalBusyTab(
                tabID: tab.id, title: tab.nameForPrompts, processNames: names, includesClaude: includesClaude,
                includesCodex: includesCodex
            )
            busy.append(entry)
        }
        return busy
    }

    /// What closing `session` would end: `closingActivity()` where the session reads the shell's jobs.
    static func closingActivity(of session: any TerminalSession) async -> TerminalForegroundActivity {
        if let jobs = session as? any ShellJobReporting {
            return await jobs.closingActivity()
        }
        return await session.foregroundActivity()
    }

    /// × on a tab (and ⌘W through `requestCloseSelectedTab`): closes it at once when nothing but the idle shell runs
    /// in it; otherwise asks first and closes only on Terminate. Works for any tab id. Returns the task (awaited by
    /// tests); a tab without a running shell is closed before this returns.
    @discardableResult
    func requestCloseTab(id: UUID) -> Task<Void, Never> {
        guard let tab = tabs.first(where: { $0.id == id }), tab.isRunning else {
            closeTab(id: id)
            return Task {}
        }
        return Task { [weak self] in
            guard let self, await confirmTermination(scope: .tab, ids: [id]) else {
                return
            }
            await readFolderForReopen(of: id) // REOPENTAB: back where the shell was.
            closeTab(id: id)
        }
    }

    /// Closes the selected tab without asking (⌘W goes through `requestCloseSelectedTab()`, which asks when busy).
    func closeSelectedTab() {
        guard let selectedTabID else {
            return
        }
        closeTab(id: selectedTabID)
    }

    /// ⌘W while a terminal has focus: the focused tab (the panel's or the editor area's), else the panel's selected
    /// one; `nil` when there is neither.
    @discardableResult
    func requestCloseSelectedTab() -> Task<Void, Never>? {
        guard let id = focusedTab?.id ?? selectedTabID else {
            return nil
        }
        return requestCloseTab(id: id)
    }

    /// Probes the tabs (all, or those in `ids`) and, when any is busy, asks Terminate / Cancel in this window.
    /// Returns whether closing may go on (`true` when nothing is busy). Closing the whole panel (no `ids`) first reads
    /// the shells' folders for the restore (`captureFolders()`), while they still run.
    func confirmTermination(scope: TerminalTerminationPrompt.Scope, ids: [UUID]? = nil) async -> Bool {
        if ids == nil {
            await captureFolders()
        }
        let busy = await busyTabs(ids)
        guard !busy.isEmpty else {
            return true
        }
        return await terminationPrompter.ask(TerminalTerminationPrompt(scope: scope, entries: busy))
    }
}
