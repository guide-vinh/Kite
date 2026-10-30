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
}
