/// Whether a terminal session's shell reports its prompts and commands to Kite (shell integration, FR-TERM-19).
public enum ShellIntegrationStatus: Sendable, Equatable {
    /// Turned off in Settings, and only that (`TerminalConfiguration.shellIntegration` is `nil` and there is no
    /// `shellIntegrationFailure`).
    case off
    /// On in Settings, but this app run could not install the scripts (`TerminalConfiguration.shellIntegrationFailure`,
    /// brief 49 fix round 2, S2): the session starts without it and the UI shows the error.
    case unavailable(ShellIntegrationError)
    /// The session's shell is not one Kite integrates with (only zsh is); the shell's file name.
    case unsupportedShell(String)
    /// Integration was injected, but no valid mark has arrived yet.
    case waiting
    /// The shell sent a valid shell integration mark.
    case active
}
