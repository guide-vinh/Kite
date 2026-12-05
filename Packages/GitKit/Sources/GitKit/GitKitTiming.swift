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
    /// `git rev-parse --verify` / `check-ref-format`: one ref lookup, metadata only.
    public static let refQueryTimeout: Duration = .seconds(10)
    /// `git for-each-ref refs/heads/`: reads one commit per branch; even hundreds of branches finish quickly.
    public static let branchListTimeout: Duration = .seconds(10)
    /// `git switch` / `git branch`: rewrites every file that differs between the branches (a large checkout on a
    /// slow disk) and runs the user's post-checkout hook.
    public static let switchTimeout: Duration = .seconds(60)
    /// `git stash push --include-untracked`: hashes every changed and untracked file, then resets the worktree.
    public static let stashTimeout: Duration = .seconds(60)
    /// `git diff` of one file (also `diff --name-only` between branches and `ls-tree -r`): bounded by file / tree
    /// size; the output limit stops a runaway diff earlier.
    public static let diffTimeout: Duration = .seconds(30)
    /// `git ls-files --unmerged -- <path>`: reads the index entries of one path, metadata only.
    public static let unmergedQueryTimeout: Duration = .seconds(10)
    /// `git add` / `restore` / `reset` / `rm --cached`: may hash many large files (stage all in a big worktree).
    public static let indexUpdateTimeout: Duration = .seconds(60)
    /// `git apply [--check] [--cached] [-R]` of a one-hunk patch: reads and rewrites one file (or its index entry).
    public static let applyTimeout: Duration = .seconds(30)
    /// `git clean -f` of one batch: deletes up to `GitKitLimits.cleanMaxPathsPerBatch` files.
    public static let cleanTimeout: Duration = .seconds(60)
    /// `git commit`: the user's pre-commit / commit-msg hooks may run linters or test suites.
    public static let commitTimeout: Duration = .seconds(300)
    /// `git add` into a snapshot's private index (tracked changes, then untracked files): hashes every changed file;
    /// a fresh clone's first snapshot without a stat cache may hash the whole worktree.
    public static let snapshotAddTimeout: Duration = .seconds(120)
    /// `git write-tree` from a snapshot's private index: writes one tree object per changed folder.
    public static let snapshotWriteTreeTimeout: Duration = .seconds(30)
    /// `git diff-tree -r --name-status --find-renames` between two snapshot trees; rename detection compares the
    /// added and deleted blobs.
    public static let sessionDiffTreeTimeout: Duration = .seconds(30)
    /// `git worktree list`: reads the worktree records in the common git folder, metadata only.
    public static let worktreeListTimeout: Duration = .seconds(10)
    /// `git worktree add`: a full checkout of the start commit into an empty folder (every file of the project, not
    /// only the ones that differ, as for `switchTimeout`), smudge filters such as LFS, and the post-checkout hook. A
    /// very large repository on a slow disk can take minutes, so it gets the commit budget, not the switch one.
    public static let worktreeAddTimeout: Duration = .seconds(300)
    /// `git worktree remove`: checks the worktree is clean (a status walk), then deletes every file of the folder.
    public static let worktreeRemoveTimeout: Duration = .seconds(120)
    /// `git config --get` / `git config <key> <value>`: one config file read or rewritten.
    public static let configTimeout: Duration = .seconds(10)
    /// `git rev-list --count <base>..<head>`: walks the commits not in the base; long-lived branches have thousands.
    public static let revListCountTimeout: Duration = .seconds(30)
    /// `git merge-base <base> HEAD`: walks both histories back to their common commit; long-lived branches have
    /// thousands of commits.
    public static let mergeBaseTimeout: Duration = .seconds(30)
}
