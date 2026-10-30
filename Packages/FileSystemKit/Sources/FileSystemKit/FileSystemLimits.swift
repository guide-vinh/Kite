/// Size limits of FileSystemKit's search services.
public enum FileSystemLimits {
    /// Find in Files (folder walk) skips files larger than this many bytes: 2 MiB is far beyond typical source files
    /// and keeps one file's line split fast.
    public static let contentSearchMaxFileBytes = 2 * 1024 * 1024
    /// Matching lines reported per file before moving on to the next file (same role as `git grep --max-count`).
    public static let contentSearchMaxMatchesPerFile = 100
    /// Quick Open checks for cancellation once every this many candidates while scoring.
    public static let indexSearchCancellationStride = 4096
}
