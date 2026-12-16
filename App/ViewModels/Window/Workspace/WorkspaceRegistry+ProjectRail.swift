import CoreKit
import Foundation

/// The project rail reads the open projects from the registry: their order, each one's git panel state and its
/// terminal tabs' bell marks and "needs you" states (observed, no extra git calls) and what its terminal sessions run.
extension WorkspaceRegistry: ProjectRailSource {
    func railSnapshot(for url: URL) -> ProjectRailSnapshot? {
        existingWorkspace(for: url).map { workspace in
            ProjectRailSnapshot(
                gitState: workspace.git.state,
                hasBellMark: workspace.terminal.tabs.contains { $0.bell.isMarked },
                needsAttention: workspace.terminal.tabs.contains { $0.agentState == .needsAttention }
            )
        }
    }

    /// The running tabs' foreground activity (`busyTabs()`: only tabs whose foreground is not the idle shell). The same
    /// round also tells the workspace's terminal which pills run an AI agent (round 3: no second probe loop) and, while
    /// the menu bar wants them, reads those tabs' facts (step 52, `refreshAgentFacts(using:)`).
    func terminalActivities(for url: URL) async -> [TerminalForegroundActivity] {
        guard let workspace = existingWorkspace(for: url) else {
            return []
        }
        let busy = await workspace.terminal.busyTabs()
        workspace.terminal.noteForegroundActivity(busy)
        await workspace.terminal.refreshAgentFacts(using: agentFacts)
        return busy.map {
            .running(processNames: $0.processNames, includesClaude: $0.includesClaude, includesCodex: $0.includesCodex)
        }
    }

    /// RCRESUME2 (FR-TERM-108): before the app quits, every open project's Claude tabs write their Remote Control and
    /// `--add-dir` folders with the record (`TerminalTabsViewModel.captureAgentLaunchOptions(using:)`).
    func captureAgentLaunchOptions() async {
        for workspace in openWorkspaces {
            await workspace.terminal.captureAgentLaunchOptions(using: agentFacts)
        }
    }
}
