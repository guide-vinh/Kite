# Step 4 GitKit service accepted
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **`GitService.status(at:)` returns `GitRepositoryStatus`** (repo root + `GitStatus` + operation in progress:
  merge/rebase). The step-3 model is unchanged.
- **`GitError.commandFailed` never carries stderr.** Stderr is only inspected to detect "not a repository", because
  it can contain paths, credentialed remote URLs or hook output. Add specific error cases when a real need appears.
- **Untracked files are listed with `--untracked-files=all`,** ignoring the user's `status.showUntrackedFiles`, so
  the panel is consistent.
- **The repo-locating variables are stripped from the inherited environment** (`GIT_DIR`, `GIT_WORK_TREE`,
  `GIT_INDEX_FILE`, `GIT_COMMON_DIR`, `GIT_OBJECT_DIRECTORY`, `GIT_NAMESPACE`), so git always inspects the opened
  folder.
- **`CLIIgnoreChecker` uses `git check-ignore -z --stdin`** in batches, through the new
  `ProcessRunner.standardInput`.
  - Supervisor re-checked the step-2 delta: only `ProcessRunner.swift`, `FoundationProcessRunner.swift`,
    `StandardInputFeeder.swift` (new) and `FakeProcessRunner.swift` changed; the 5-argument call is kept; the 48
    original ProcessKit tests pass, plus 7 new.
- **Known limitations:**
  - a repository root path containing a newline gives `parseFailed`;
  - cherry-pick and revert in progress are not detected;
  - a process killed by a signal is reported as `commandFailed(-signal)`.
- ADR: [0009](../0009-process-runner-stdin.md), [0010](../0010-git-cli-integration.md), [0021](../0021-logging-policy.md)
