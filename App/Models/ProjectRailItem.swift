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

    var id: URL {
        url
    }

    /// Whether the project has uncommitted changes (the bottom-left badge).
    var isDirty: Bool {
        changedFileCount > 0
    }

    init(url: URL, snapshot: ProjectRailSnapshot, terminal: ProjectTerminalStatus) {
        self.url = url
        name = url.lastPathComponent
        initials = ProjectInitials.make(from: url.lastPathComponent)
        avatar = ProjectAvatarColor(path: url)
        branch = snapshot.branch
        changedFileCount = snapshot.changedFileCount
        isTerminalRunning = terminal.isTerminalRunning
        claude = terminal.claude
    }
}
