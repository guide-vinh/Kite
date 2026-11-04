import CoreKit
import Foundation

/// The project rail reads the open projects from the registry: their order, each one's git panel state (observed, no
/// extra git calls) and what its terminal sessions run.
extension WorkspaceRegistry: ProjectRailSource {
    func railSnapshot(for url: URL) -> ProjectRailSnapshot? {
        existingWorkspace(for: url).map { ProjectRailSnapshot(gitState: $0.git.state) }
    }

    /// The running tabs' foreground activity (`busyTabs()`: only tabs whose foreground is not the idle shell).
    func terminalActivities(for url: URL) async -> [TerminalForegroundActivity] {
        guard let workspace = existingWorkspace(for: url) else {
            return []
        }
        return await workspace.terminal.busyTabs().map {
            .running(processNames: $0.processNames, includesClaude: $0.includesClaude)
        }
    }
}
