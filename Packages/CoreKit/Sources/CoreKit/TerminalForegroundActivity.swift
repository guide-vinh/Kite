/// What runs in the foreground of a terminal session's pty.
public enum TerminalForegroundActivity: Sendable, Equatable {
    /// The login shell itself is the foreground process group, or no live process (not started / exited).
    case idle
    /// Another process group is in the foreground. Names are unique, in pid order; empty when none could be read.
    /// `includesClaude`: one of the processes is the Claude Code CLI by its resolved executable path (a path component
    /// named `claude`, see TerminalKit's `ClaudeExecutableRule`); only the path is used, never the arguments.
    /// `includesCodex`: one of them is the Codex CLI the same way (a path component named `codex`, TerminalKit's
    /// `CodexExecutableRule`; step 50 A8).
    case running(processNames: [String], includesClaude: Bool = false, includesCodex: Bool = false)

    /// Whether Claude Code or Codex runs in the foreground (⌘V of an image sends them ⌃V, step 50 A8).
    public var runsAIAgent: Bool {
        guard case let .running(_, includesClaude, includesCodex) = self else {
            return false
        }
        return includesClaude || includesCodex
    }
}
