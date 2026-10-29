/// Where a `ShellEnvironment`'s variables came from.
public enum ShellEnvironmentSource: Sendable, Equatable {
    /// Captured from the user's login shell.
    case loginShell
    /// The app's own environment, because capturing failed for `reason`.
    case fallback(ShellEnvironmentFallbackReason)
}
