# 0009 — `ProcessRunner` standard input for `check-ignore --stdin`
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- The `.gitignore` filter needs `IgnoreChecking`, implemented in GitKit as `git check-ignore -z --stdin`
  (DECISIONS "Project structure", 2026-10-28).
- The step-2 `ProcessRunner` had no stdin: the child's stdin was the null device.
- To keep accepted step-2 code untouched, the Supervisor first chose **option B**: `CLIIgnoreChecker` passes the paths
  as arguments, `git check-ignore -z -- <paths>`, in batches. This was decided **without checking git's real
  behaviour** (DECISIONS "Build gates under GNU Make 3.81", Step 4 bullet; brief `04-gitkit-service.md`).
- Round 0 of step 4 showed that real git rejects it:
  - git 2.56.0: `git check-ignore -z -- a.log` → `fatal: -z only makes sense with --stdin`, exit 128.
  - 5 real-git checker tests failed with `commandFailed(exitCode: 128)` (report `04-gitkit-service.md`).
  - Output without `-z` is C-quoted, which CLAUDE.md §5 forbids parsing.

## Decision
- **Option A:** `ProcessRunner` gains `standardInput: Data?` (before `timeout`). `nil` keeps the old behaviour
  (null device, EOF at once).
- A `public extension ProcessRunner` keeps the old 5-argument `run`, which forwards `standardInput: nil`, so existing
  callers (for example `LoginShellEnvironmentProvider`) compile unchanged.
- The change to accepted step-2 code is limited to 4 files:
  - `Packages/CoreKit/Sources/CoreKit/ProcessRunner.swift`
  - `Packages/ProcessKit/Sources/ProcessKit/FoundationProcessRunner.swift`
  - `Packages/ProcessKit/Sources/ProcessKit/StandardInputFeeder.swift` (new, internal)
  - `Packages/ProcessKit/Tests/ProcessKitTests/FakeProcessRunner.swift`
- `StandardInputFeeder`: sets `F_SETNOSIGPIPE` on the write end before launch (failure → `.launchFailed`), writes
  through `DispatchIO` concurrently with the output drains, logs write errors at debug level with the errno only.
  It is a `final class … : Sendable` with only `let` properties (no `@unchecked Sendable`).
- `CLIIgnoreChecker` runs `git check-ignore -z --stdin`; stdin = each relative path followed by NUL, in batches of
  1000 paths or 256 KiB (`GitKitLimits`).

## Alternatives considered
- **Option B, paths as arguments (`check-ignore -z -- <paths>`)** — rejected because git 2.56.0 refuses `-z` without
  `--stdin` (exit 128).
- **Option B without `-z`** — rejected because the output is C-quoted; §5 allows machine-readable output only.
- **Defer stdin support until a feature needs it** — the original step-4 plan; superseded because the ignore filter
  is that feature.

## Consequences
### Positive
- Ignore checks use NUL-separated input and output, so names with spaces, unicode, newlines or a leading `-` work
  (tested on real git).
- No caller of the 5-argument `run` changed.
### Negative
- Accepted step-2 code was reopened and had to be re-reviewed in step 4.
- No test drives a grandchild that keeps the stdin pipe open; `stop()` is the safeguard (review `04-gitkit-service.md`).
### Follow-ups
- **Lesson (DECISIONS):** verify tool behaviour before choosing an option.

## Evidence
- Supervisor and Lead each reproduced `git check-ignore -z -- a.log` → exit 128 on git 2.56.0;
  `printf 'a.log\0' | git check-ignore -z --stdin` → `a.log\0` (review `04-gitkit-service.md`).
- New `FoundationProcessRunnerStandardInputTests.swift` (7 tests): exact bytes incl. NUL and unicode; 2 MiB in and
  2 MiB out without deadlock; `exit 7` with 2 MiB unread → `.exited(7)`, no SIGPIPE; `head -c 10`; nil and empty
  stdin → EOF; `sleep 60` that never reads, 1 s timeout → `.timedOut`.
- ProcessKit: the 48 original tests pass, plus 7 new (55). GitKit: 79 tests (45 parser + 34 new). `make lint` clean.
- Supervisor re-checked the step-2 delta: only the 4 files above changed (DECISIONS "Step 4 GitKit service accepted").

## References
- [DECISIONS — Build gates under GNU Make 3.81 (Step 4 bullet and Correction)](../DECISIONS.md#2026-10-29--build-gates-under-gnu-make-381)
- [DECISIONS — Step 4 GitKit service accepted](../DECISIONS.md#2026-10-29--step-4-gitkit-service-accepted)
- Brief [`04-gitkit-service.md`](../slp/briefs/04-gitkit-service.md) (Fix round 1, F1a/F1b),
  review [`04-gitkit-service.md`](../slp/reviews/04-gitkit-service.md),
  report [`04-gitkit-service.md`](../slp/reports/04-gitkit-service.md)
- Commits: `0bd8312` (decision: switch to option A), `e8099e4` (implementation), `e8b771f` (merge)
- Related: [0010](0010-git-cli-integration.md)
