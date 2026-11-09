/// Whether the AI command-line tool of a new AI session can be started by the user's shell.
public enum AIToolAvailability: Sendable, Equatable {
    /// The shell can run the name (on `PATH`, or an alias or function of the user's shell).
    case found
    /// The shell reported that it has no such command.
    case notFound
    /// Could not be decided (no usable shell, the probe timed out or failed, or the name depends on the folder):
    /// the command is typed anyway and the shell reports what it finds.
    case undetermined
}
