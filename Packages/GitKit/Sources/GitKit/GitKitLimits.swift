/// Size limits for git commands run by GitKit.
public enum GitKitLimits {
    /// Paths per `git check-ignore` process; keeps each process short and its output small.
    public static let checkIgnoreMaxPathsPerBatch = 1000
    /// Bytes of stdin per `git check-ignore --stdin` process, counted as `utf8.count + 1` (NUL) per path.
    /// stdin has no kernel size limit; this bounds the payload held in memory and the work (and so the
    /// time against `GitKitTiming.checkIgnoreTimeout`) of one process. 256 KiB is a few thousand typical
    /// paths, more than one expanded folder of the file tree needs.
    public static let checkIgnoreMaxInputBytesPerBatch = 256 * 1024
    /// `git grep --max-count`: matching lines reported per file, so one huge file cannot fill the whole result.
    public static let grepMaxCountPerFile = 100
    /// Bytes of `git grep` stdout held for one Find in Files search; on reaching it git is stopped and the result is
    /// marked truncated. Sized to hold the app's result limit (`Limits.findInFilesResultLimit`, 2,000 lines) with room
    /// to spare: 8 MiB is 4 KiB per record (path, numbers and a long line), while a typical record is under 200 bytes.
    /// It bounds memory when a one-letter query or `.` matches millions of lines, or a minified file has huge lines.
    public static let grepMaxOutputBytes = 8 * 1024 * 1024
}
