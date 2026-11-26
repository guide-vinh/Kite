# G2: session baseline as a tree object written through a temporary index (Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** Supervisor, PO full authority 2026-11-24

- *Context:* ADE roadmap G2: when an agent runs in a Kite AI tab, the user must review what that session changed,
  apart from the rest of the dirty tree and the user's own earlier edits. Kite must not change the user's index,
  worktree or refs (`CLAUDE.md §5`), and the diff must include files the agent created (untracked).
- *Decision:* At AI session start GitKit (`CLIGitSnapshotService`, protocol `GitSnapshotting` in CoreKit) copies the
  user's index (when it exists, for its stat cache) to a private temporary file, then with `GIT_INDEX_FILE` set to it
  runs `git add -u`, adds the untracked, not ignored files below `GitKitLimits.snapshotMaxFileBytes` with
  `--pathspec-from-file -z` and literal pathspecs, and `git write-tree`. The tree id is the baseline, kept with the tab
  in memory. Review takes a second snapshot of now the same way and lists `git diff-tree -r -z --name-status
  --find-renames <base> <now>`; one file's diff is `git diff <base> <now> -- <path>` in the existing diff tab. Too
  many or too large untracked files give no baseline and a readable reason. The command waits for the baseline up to
  a named limit; later baselines (and those for agents started by hand) are marked "taken after the start".
- *Alternatives considered:* `git stash create`: needs a commit, skips untracked files unless `-u`, which really stashes;
  and it writes a commit. A hidden ref (`refs/kite/...`): survives gc but adds a ref to the user's repository, which
  the brief rules out. `git diff <tree>` against the worktree: does not show untracked files created after the
  baseline. Copying files to a cache folder: duplicates the project on disk and needs its own diff. An empty temporary
  index with `git add -A`: rehashes every file, slow on 50k-file repositories.
- *Consequences:* Each snapshot writes unreferenced loose objects (only for changed and untracked content); normal
  `git gc` prunes them after its expiry (two weeks by default), so a baseline older than that may be lost if the user
  runs gc, and the diff then fails with a readable error. `git add` applies the repository's clean filters (such as
  LFS), as the existing worktree diff already does. Two sessions in one tree each keep their own baseline; the view
  says changes may include the other session's. Every untracked file left out (too large, nested repository, not a
  regular file, vanished, unreadable) is reported with its reason and counted in the session view (Supervisor
  2026-11-25, no silent drops). G4 may persist the baseline later.
