/// Whether a terminal session's shell reports its prompts and commands to Kite (shell integration, FR-TERM-19).
public enum ShellIntegrationStatus: Sendable, Equatable {
    /// Turned off in Settings (`TerminalConfiguration.shellIntegration` is `nil`).
    case off
    /// The session's shell is not one Kite integrates with (only zsh is); the shell's file name.
    case unsupportedShell(String)
    /// Integration was injected, but no valid mark has arrived yet.
    case waiting
    /// The shell sent a valid shell integration mark.
    case active
}
