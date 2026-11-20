/// Named sizes used by ProcessKit.
public enum ProcessKitLimits {
    /// Bytes asked for per read while draining a pipe that has an output limit. 64 KiB is the macOS pipe buffer size,
    /// so one read takes what the child could write without blocking; the limit check runs between reads.
    public static let outputReadChunkBytes = 64 * 1024
    /// Distinct problems listed per build output; more are only counted (`BuildProblemReport.omittedCount`).
    public static let maxBuildProblems = 500
    /// Output lines longer than this many UTF-8 bytes are skipped by the problem parser: 16 KiB holds the longest
    /// real diagnostics (Swift generic type errors) while keeping one line's scan bounded.
    public static let buildOutputMaxLineBytes = 16 * 1024
    /// The problem parser reads at most this many UTF-8 bytes of output; whole lines past it are not parsed.
    public static let buildOutputMaxBytes = 16 * 1024 * 1024
}
