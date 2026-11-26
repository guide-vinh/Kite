# G5: the base branch is recorded as `branch.<new>.kiteBase` in the repository config (G5 Lead; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** G5 Lead; Supervisor, PO full authority 2026-11-24

- *Context:* G2 must offer the worktree branch's diff against its base branch, and the removal check counts commits
  not in the base. Git does not record where a branch started from.
- *Decision:*
  - At creation, in the same user action, Kite runs `git config branch.<new>.kiteBase <branch it started from>`.
    Absent (detached start, older worktree, unset), the base falls back to the main worktree's current branch.
  - If that config write fails after `git worktree add` succeeded, the worktree counts as created: the service throws
    `.worktreeBaseNotRecorded`, and the app opens the worktree with its AI tab as usual and shows that notice in the
    new project's banner (tests: GitKit `GitWorktreeRemovalInvocationTests` `aFailedBaseRecordThrowsBaseNotRecordedAfterTheAdd`, `WorktreeSessionLauncherTests`
    `aBaseThatWasNotRecordedOpensTheProjectWithANotice`, `WorktreeNamePromptTests`).
- *Alternatives considered:*
  - `branch.<new>.merge` / upstream tracking of the local base. Rejected: it changes what `git pull` and `git status`
    do for the user's branch.
  - A Kite-side store (UserDefaults or a file). Rejected: it goes stale when the branch is renamed or deleted outside
    Kite; git drops the `branch.<new>` section with the branch.
  - Roll back the worktree when the config write fails. Rejected: removing a folder git just made, without the user,
    is a destructive operation not tied to an explicit action; the fallback base still works.
- *Consequences:*
  - The key is visible in `.git/config`; `git branch -m` carries it, `git branch -D` drops it.
  - A wrong fallback base only changes which commits count as unmerged and what "Against <base>" shows; nothing is
    removed on it without the dialogs.
