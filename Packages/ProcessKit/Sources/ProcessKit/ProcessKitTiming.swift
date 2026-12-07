/// Named durations used by ProcessKit.
public enum ProcessKitTiming {
    /// Upper bound for `$SHELL -l -i -c ...` (rc files with nvm/conda can be slow; launch must not hang on them).
    public static let loginShellEnvironmentTimeout: Duration = .seconds(10)
    /// Upper bound for the login-shell probe of a new AI session (`command -v`): half the startup capture, because the
    /// user is waiting for a tab; when it is reached the command is typed anyway and the shell reports the result.
    public static let aiToolProbeTimeout: Duration = .seconds(5)
    /// Upper bound for each check before a Claude Code session gets Kite's status line recorder (the version, the
    /// shell's alias, the recorder itself): the user waits for the line; when it is reached the plain line is typed.
    public static let claudeLaunchCheckTimeout: Duration = .seconds(3)
    /// Time between SIGTERM and SIGKILL when a process is stopped after a timeout or cancellation.
    public static let terminationGracePeriod: Duration = .seconds(2)
    /// How far an AI session's recorded start may be from the process start read with libproc (step 52): Claude Code
    /// writes `startedAt` once its runtime is up, and a reused pid differs by far more.
    public static let agentStartTimeTolerance: Duration = .seconds(5)
    /// File change events of an open Chat view's transcript are read together after this pause (CHATVIEW design §4):
    /// Claude Code writes several lines per block, and one read per burst keeps the view's updates few.
    public static let chatTranscriptCoalesce: Duration = .milliseconds(100)
}
