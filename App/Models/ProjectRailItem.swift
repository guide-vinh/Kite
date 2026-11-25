import Foundation

/// One tile of the project rail: an open project with its avatar and live status.
struct ProjectRailItem: Sendable, Equatable, Identifiable {
    /// The project's canonical folder URL.
    let url: URL
    let name: String
    let initials: String
    private(set) var avatar: ProjectAvatarColor
    /// `nil`: not a repository, or unknown yet. Detached HEAD uses the git panel's short form.
    let branch: String?
    let changedFileCount: Int
    let isTerminalRunning: Bool
    let claude: ProjectClaudeActivity
    /// Which agent runs (Claude Code or Codex); `nil` when none (step 50 A2).
    let agent: TerminalAgentKind?
    /// A foreground job's name for the expanded row ("node", "claude"); `nil` when no terminal job runs.
    let foregroundProcess: String?
    /// One of the project's terminal tabs rang its bell while out of view and was not looked at yet (the top-left
    /// badge); it clears as the tab's own mark does.
    let hasBellMark: Bool
    /// One of the project's terminal tabs needs the user (bell, OSC 9 / 777 or a long command's end in a tab not seen,
    /// `TerminalTab.agentState`, step 50 A3); it clears as the tab's own mark does.
    let needsAttention: Bool

    var id: URL {
        url
    }

    /// Whether the tile shows the attention mark (the bell badge): a bell mark or "needs you".
    var showsAttentionMark: Bool {
        hasBellMark || needsAttention
    }

    /// Whether the project has uncommitted changes (the bottom-left badge).
    var isDirty: Bool {
        changedFileCount > 0
    }

    /// The same item drawn in `avatar` (G5-C: a linked worktree under its main repository takes that tile's colour).
    func drawn(in avatar: ProjectAvatarColor) -> ProjectRailItem {
        var item = self
        item.avatar = avatar
        return item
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
        needsAttention = snapshot.needsAttention
        isTerminalRunning = terminal.isTerminalRunning
        claude = terminal.claude
        agent = terminal.agent
        self.foregroundProcess = terminal.isTerminalRunning ? foregroundProcess : nil
    }
}
