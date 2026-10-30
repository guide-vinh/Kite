/// Time limits for git commands run by GitKit.
public enum GitKitTiming {
    /// `git status` walks the whole worktree; large repositories on slow disks can take many seconds.
    public static let statusTimeout: Duration = .seconds(30)
    /// `git rev-parse` only reads repository metadata, so it should finish almost instantly.
    public static let repositoryProbeTimeout: Duration = .seconds(10)
    /// One `git check-ignore` batch evaluates up to `GitKitLimits.checkIgnoreMaxPathsPerBatch` paths.
    public static let checkIgnoreTimeout: Duration = .seconds(30)
    /// `git ls-files` lists the whole index plus untracked files (tens of thousands of paths in large projects).
    public static let lsFilesTimeout: Duration = .seconds(30)
    /// `git grep` reads every searched file; a large repository on a slow disk can take a while.
    public static let grepTimeout: Duration = .seconds(60)
}
