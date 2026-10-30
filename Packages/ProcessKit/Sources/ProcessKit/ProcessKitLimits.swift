/// Named sizes used by ProcessKit.
public enum ProcessKitLimits {
    /// Bytes asked for per read while draining a pipe that has an output limit. 64 KiB is the macOS pipe buffer size,
    /// so one read takes what the child could write without blocking; the limit check runs between reads.
    public static let outputReadChunkBytes = 64 * 1024
}
