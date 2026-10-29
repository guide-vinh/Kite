/// Why the login-shell environment could not be captured.
public enum ShellEnvironmentFallbackReason: Sendable, Equatable {
    /// Neither `$SHELL` nor the account shell is an executable file.
    case noUsableShell
    /// The shell could not be launched, timed out or was cancelled.
    case processFailed(ProcessError)
    /// The shell ended with anything other than `.exited(0)`.
    case unsuccessfulExit(ProcessExitStatus)
    /// The begin marker was not found in the shell's output.
    case markerMissing
    /// The marker was found but no valid entry followed it.
    case unparsableOutput
}
