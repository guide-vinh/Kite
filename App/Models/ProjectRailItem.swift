import Foundation

/// One tile of the project rail: an open project with its avatar and live status.
struct ProjectRailItem: Sendable, Equatable, Identifiable {
    /// The project's canonical folder URL.
    let url: URL
    let name: String
    let initials: String
    let avatar: ProjectAvatarColor
    /// `nil`: not a repository, or unknown yet. Detached HEAD uses the git panel's short form.
    let branch: String?
    let changedFileCount: Int
    let isTerminalRunning: Bool
    let claude: ProjectClaudeActivity
    /// A foreground job's name for the expanded row ("node", "claude"); `nil` when no terminal job runs.
    let foregroundProcess: String?
    /// One of the project's terminal tabs rang its bell while out of view and was not looked at yet (the top-left
    /// badge); it clears as the tab's own mark does.
    let hasBellMark: Bool

    var id: URL {
        url
    }

    /// Whether the project has uncommitted changes (the bottom-left badge).
    var isDirty: Bool {
        changedFileCount > 0
    }

    /// `avatarOverride`: the colour picked in the Color ▸ menu (`nil`: the hash colour).
    init(
        url: URL,
        snapshot: ProjectRailSnapshot,
        terminal: ProjectTerminalStatus,
        foregroundProcess: String? = nil,
        avatarOverride: ProjectAvatarColor? = nil
    ) {
        self.url = url
        name = url.lastPathComponent
        initials = ProjectInitials.make(from: url.lastPathComponent)
        avatar = avatarOverride ?? ProjectAvatarColor(path: url)
        branch = snapshot.branch
        changedFileCount = snapshot.changedFileCount
        hasBellMark = snapshot.hasBellMark
        isTerminalRunning = terminal.isTerminalRunning
        claude = terminal.claude
        self.foregroundProcess = terminal.isTerminalRunning ? foregroundProcess : nil
    }
}
