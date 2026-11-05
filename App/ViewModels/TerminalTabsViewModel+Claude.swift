import CoreKit
import Foundation

/// Which terminal pills show the Claude sparkle (round 3 item 5). No probe of its own: the project rail's poller
/// (`ProjectRailActivityPoller`, through `WorkspaceRegistry.terminalActivities(for:)`) already reads every running
/// tab's foreground job each round (`busyTabs()`), and hands the result here. A tab counts as Claude by the rail's rule
/// (`ProjectTerminalStatus`: the executable name `claude`, or TerminalKit's `includesClaude` path rule).
extension TerminalTabsViewModel {
    /// Records one probe round's busy tabs. Only a change is written, so an unchanged round redraws nothing.
    func noteForegroundActivity(_ busy: [TerminalBusyTab]) {
        let ids = Set(busy.filter(Self.isClaude).map(\.tabID))
        if ids != claudeTabIDs {
            claudeTabIDs = ids
        }
    }

    /// Whether the tab `id` ran Claude Code at the last probe round.
    func isClaudeTab(_ id: UUID) -> Bool {
        claudeTabIDs.contains(id)
    }

    private static func isClaude(_ tab: TerminalBusyTab) -> Bool {
        let activity = TerminalForegroundActivity.running(
            processNames: tab.processNames, includesClaude: tab.includesClaude
        )
        return ProjectTerminalStatus(activities: [activity]).claude == .running
    }
}
