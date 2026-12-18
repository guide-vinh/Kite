import CoreKit
import Foundation

/// UPDATEWAIT: which tabs hold an update relaunch (`UpdateRelaunchGuard`). The quit question's probe
/// (`closingActivity(of:)`, `+Termination`: the foreground job, else the shell's background jobs) with one difference:
/// Claude Code or Codex idle at its prompt does not
/// count (its tab is resumed after the update, AUTORESUME), while an agent that runs a command does (a tool command,
/// such as a 15-minute script, runs outside the agent's process group: `AgentCommandReporting`).
extension TerminalTabsViewModel {
    /// The running tabs whose foreground job would be stopped by the update relaunch, in tab order.
    func updateBusyTabs() async -> [TerminalBusyTab] {
        var busy: [TerminalBusyTab] = []
        for tab in tabs where tab.isRunning {
            guard let session = tab.session else {
                continue
            }
            let activity = await Self.closingActivity(of: session)
            guard case let .running(names, includesClaude, includesCodex) = activity else {
                continue
            }
            let runsCommand = activity.agent == nil
                ? false
                : await (session as? any AgentCommandReporting)?.runsDetachedCommand() ?? false
            guard Self.blocksUpdate(activity, agentRunsCommand: runsCommand) else {
                continue
            }
            busy.append(TerminalBusyTab(
                tabID: tab.id, title: tab.nameForPrompts, processNames: names, includesClaude: includesClaude,
                includesCodex: includesCodex
            ))
        }
        return busy
    }

    /// The rule: the idle shell never blocks; a job that is not an agent always does; an agent only while it runs a
    /// command of its own.
    static func blocksUpdate(_ activity: TerminalForegroundActivity, agentRunsCommand: Bool) -> Bool {
        guard case .running = activity else {
            return false
        }
        return activity.agent == nil || agentRunsCommand
    }
}
