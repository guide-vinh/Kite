/// What runs in the foreground of a terminal session's pty.
public enum TerminalForegroundActivity: Sendable, Equatable {
    /// The login shell itself is the foreground process group, or no live process (not started / exited).
    case idle
    /// Another process group is in the foreground. Names are unique, in pid order; empty when none could be read.
    /// `includesClaude`: one of the processes is the Claude Code CLI by its resolved executable path (a path component
    /// named `claude`, see TerminalKit's `ClaudeExecutableRule`); only the path is used, never the arguments.
    case running(processNames: [String], includesClaude: Bool = false)
}
