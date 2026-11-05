import Foundation

/// Finds the open project window's workspace for a terminal session's project root (brief T12w B3).
/// `WorkspaceRegistry` conforms; tests pass a fake.
@MainActor
protocol TerminalLinkWorkspaceLookup: AnyObject {
    /// The workspace open for `projectRoot`, or `nil` when no window shows that project.
    func terminalLinkWorkspace(for projectRoot: URL) -> (any TerminalLinkFileOpening)?
}

extension WorkspaceRegistry: TerminalLinkWorkspaceLookup {
    func terminalLinkWorkspace(for projectRoot: URL) -> (any TerminalLinkFileOpening)? {
        existingWorkspace(for: projectRoot)
    }
}
