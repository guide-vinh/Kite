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
    /// Bytes of `git diff` stdout held for one file's diff; beyond it the diff is `.tooLarge`. A diff view is not
    /// useful for multi-megabyte patches, and 4 MiB still holds e.g. 40,000 lines of 100 bytes (more than
    /// `diffMaxLines`), so for ordinary text the line limit is the one that applies.
    public static let diffMaxOutputBytes = 4 * 1024 * 1024
    /// Hunk lines parsed for one file's diff; beyond it the diff is `.tooLarge`. 20,000 lines keeps the parsed model
    /// and the view that renders it small, and is far more than anyone reviews line by line.
    public static let diffMaxLines = 20000
    /// Bytes of `git commit` stdout + stderr kept in `GitError.commitFailed(output:)`: enough for a hook's error
    /// report (a linter's first few hundred lines), small enough to show in an alert.
    public static let commitOutputMaxBytes = 64 * 1024
    /// Bytes of `git switch` stdout + stderr kept in `GitError.switchFailed(output:)`: as for a commit, because a
    /// post-checkout hook's report may be just as long.
    public static let switchOutputMaxBytes = 64 * 1024
    /// Bytes of `git worktree add` / `remove` stdout + stderr kept in `.worktreeAddFailed` / `.worktreeRemoveFailed`:
    /// as for a switch (`add` runs the same checkout and post-checkout hook).
    public static let worktreeOutputMaxBytes = 64 * 1024
    /// Paths per `git clean -f -- <paths>` process; keeps each process short.
    public static let cleanMaxPathsPerBatch = 1000
    /// Argument bytes per `git clean` process, counted as `utf8.count + 1` per path (`ArgumentBatcher.byteCost`, the
    /// `+ 1` being argv's NUL). macOS `ARG_MAX` is 1 MiB for arguments AND environment together; the login-shell
    /// environment is usually a few KiB, so 256 KiB of paths leaves ample room below the limit.
    public static let cleanMaxArgumentBytesPerBatch = 256 * 1024
    /// Bytes of one untracked file a session snapshot still records; larger ones are left out and listed in
    /// `GitSnapshot.excluded` (`.tooLarge`). 5 MiB keeps generated archives, media and model files out of the object
    /// store (each snapshot hashes them again when they change) while any source file a reviewer reads fits easily.
    public static let snapshotMaxFileBytes: Int64 = 5 * 1024 * 1024
    /// Untracked, not ignored files one snapshot records; beyond it the snapshot fails (`.snapshotTooLarge`). 20,000
    /// covers a large project's legitimate new files; more usually means a build or dependency folder that is not in
    /// `.gitignore`, whose hashing would take long and fill the object store with noise.
    public static let snapshotMaxUntrackedFiles = 20000
    /// Total bytes of the untracked files one snapshot records (each below `snapshotMaxFileBytes`); beyond it the
    /// snapshot fails. 500 MiB bounds the loose objects one snapshot can write (they stay until git's gc prunes them).
    public static let snapshotMaxUntrackedBytes: Int64 = 500 * 1024 * 1024
    /// Times one snapshot lists and adds its untracked files when `git add` fails: an agent writing while the
    /// snapshot runs can delete a listed file before git reads it, and a fresh listing no longer names it. Two attempts
    /// absorb that race; a failure that repeats is real and is thrown.
    public static let snapshotUntrackedAddAttempts = 2
    /// Repositories (the opened one plus its populated submodules, nested ones included) whose filter config one
    /// `RepositoryFilterGuard` check reads. Two git processes each; 64 covers projects with many vendored submodules,
    /// and a folder with more is refused rather than run unchecked.
    public static let filterGuardMaxRepositories = 64
    /// Bytes of one hook file the trust step hashes (`RepositoryHookFiles.digest`); a larger file stands for itself by
    /// size and modification time instead, so a huge file in a hooks folder is never read whole.
    public static let hookDigestMaxBytes = 1_048_576
}
