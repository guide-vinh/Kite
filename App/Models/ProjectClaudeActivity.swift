/// Whether an AI agent (Claude Code or Codex, step 50 A2) runs in one of a project's terminals (the rail's top-right
/// badge). Which one is `ProjectTerminalStatus.agent`. Whether a tab needs the user is the separate attention mark
/// (`ProjectRailItem.needsAttention`, step 50 A3).
enum ProjectClaudeActivity: Sendable, Equatable {
    case none
    case running
}
