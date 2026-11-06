# 0010 — Git through the CLI: porcelain v2 `-z`, no stderr, clean env
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §5: use the git CLI through `ProcessRunner`, machine-readable output only, set `GIT_TERMINAL_PROMPT=0`,
  `GIT_OPTIONAL_LOCKS=0` for reads and `LC_ALL=C`; handle non-repos, detached HEAD, no commits, merge/rebase,
  submodules and unusual file names; parsers are pure and fixture-tested.
- Step 3 built the status parser; step 4 built `CLIGitService` and `CLIIgnoreChecker` on top of it.
- Open questions from step 3: what to do with invalid UTF-8 paths, and whether errors may carry stderr.

## Decision
- **Status command:** `git status --porcelain=v2 -z --branch --untracked-files=all`, parsed byte-wise by a pure
  parser (`GitStatusParser`, `StatusCodeParser`, constants in `PorcelainV2`). No unquoting, validating UTF-8 decode.
- **Invalid UTF-8 in a path fails the whole status with `parseFailed`** (strict; no lossy replacement).
- **`GitStatus.branch` is optional,** so empty input is a valid, empty status. Step 4 always passes `--branch`.
- **`GitService.status(at:)` returns `GitRepositoryStatus`** (repo root + `GitStatus` + operation in progress:
  merge/rebase). The step-3 model gets no new field; the root feeds `IgnoreChecking`.
- **`GitError.commandFailed(exitCode:)` never carries stderr.** stderr is only inspected, after exit 128, for the
  `not a git repository` marker → `GitError.notARepository`. It is never logged or stored.
- **More typed errors:** `GitError.gitNotFound` (no git on the resolved PATH; the runner is not called) and
  `GitError.processFailed(ProcessError)`. A signal kill maps to `commandFailed(exitCode: -signal)`.
- **`--untracked-files=all`** ignores the user's `status.showUntrackedFiles`, so the panel is consistent.
- **Environment (`GitEnvironment`):** inherited variables kept; `GIT_TERMINAL_PROMPT=0`, `LC_ALL=C`,
  `GIT_OPTIONAL_LOCKS=0` set; `GIT_DIR`, `GIT_WORK_TREE`, `GIT_INDEX_FILE`, `GIT_COMMON_DIR`,
  `GIT_OBJECT_DIRECTORY` and `GIT_NAMESPACE` stripped, so git always inspects the opened folder.
- Git is located through the injected `ExecutableLocating`; named constants in `GitKitTiming` and `GitKitLimits`.

## Alternatives considered
- **Human-readable `git status` output** — rejected: forbidden by CLAUDE.md §5.
- **Lossy UTF-8 decoding of paths** — rejected for Phase 1 (brief `03-gitkit-parser.md`: "no lossy replacement");
  cost: a repo with one Latin-1-named file shows no git status. Revisit if real repos hit it.
- **`commandFailed` with stderr or a sanitized summary** — rejected: stderr can contain paths, credentialed remote
  URLs or hook output. Add specific typed cases (like `notARepository`) when a real need appears.
- **Respecting `status.showUntrackedFiles`** — rejected: new directories would hide their files.
- **Adding the root/operation to `GitStatus`** — rejected: keeps the accepted step-3 model unchanged.
- **A git library instead of the CLI** — (not recorded in sources); CLAUDE.md §5 fixes the CLI.

## Consequences
### Positive
- Parsing is deterministic and locale-independent; unusual names (spaces, Vietnamese, newlines) work.
- No secrets from stderr reach the UI or logs.
- `GitError.notARepository` drives the friendly empty state in the App (STATE "7b, git API").
### Negative
- A repository **root** path containing a newline gives `parseFailed` (`rev-parse` output is line-based). File names
  with newlines are fine.
- Cherry-pick and revert in progress are not detected; only merge and rebase (`rebase-apply` also covers `git am`).
- A process killed by a signal is reported as `commandFailed(-signal)`.
- A single invalid-UTF-8 path hides the whole status.
### Follow-ups
- Add typed error cases instead of exposing stderr when a real need appears.

## Evidence
- Step 3 (review `03-gitkit-parser.md`): GitKit 45 tests; real-git sanity check of `--porcelain=v2 -z --branch` record
  shapes (unborn branch, rename `R100`, unicode paths unquoted); `make lint` 0/41 files.
- Step 4 (review `04-gitkit-service.md`): GitKit 79 tests (45 parser + 34 new), run twice by the Lead.
  - Real-git temp repos isolated with `HOME` in the temp dir, `GIT_CONFIG_NOSYSTEM=1`, empty `GIT_CONFIG_GLOBAL`,
    `GIT_CEILING_DIRECTORIES`.
  - Cases: clean, untracked, staged + unstaged, rename, delete, real merge conflict, real stopped rebase, detached
    HEAD, unborn `main`, subdirectory input, non-repo folder, modified submodule.
  - A fake-runner test asserts the environment variables set and stripped.

## References
- [DECISIONS — Step 3 GitKit parser accepted](../DECISIONS.md#2026-10-29--step-3-gitkit-parser-accepted)
- [DECISIONS — Step 4 GitKit service accepted](../DECISIONS.md#2026-10-29--step-4-gitkit-service-accepted)
- CLAUDE.md §5 (`../../CLAUDE.md`)
- Briefs/reviews/reports [`03-gitkit-parser.md`](../slp/reviews/03-gitkit-parser.md),
  [`04-gitkit-service.md`](../slp/reviews/04-gitkit-service.md)
- Commits: `d5b27f0` / `844c68a` (parser), `e8099e4` / `e8b771f` (service)
- Related: [0009](0009-process-runner-stdin.md)

> **Amendment 2026-11-06 (step 29A, Supervisor):** `GitError.commitFailed(output:)` carries the stderr of git commit (hook output) as opaque data, to show it verbatim in the commit UI. It is never parsed, never logged and excluded from `errorDescription`. This is the only error case that carries git stderr; parsing stderr stays forbidden.

> **Amendment 2026-11-06 (step 29B round 1):** `GitError.switchFailed(output:)` is the second case that carries git's output: stdout + stderr of a failed `git switch` / `git switch -c` when no conflicting files are found (a lock file, a failing hook), capped by `GitKitLimits.switchOutputMaxBytes`. Spec §3 shows that text verbatim, and `.commandFailed(exitCode:)` would show only an exit code. Same rules as `commitFailed(output:)`: opaque, never parsed, never logged, excluded from `errorDescription`. A signal keeps `.commandFailed`, and `.wouldOverwrite` still comes from the re-query, not from stderr. The sentence above ("the only error case") is superseded by this one.

> **Amendment 2026-11-07 (step 29B round 3):** the commit area adds five reads and rules to `GitCommitting` / `CommitViewModel`, all on the rules above.
> - **Identity by exit code.** `isIdentityConfigured` runs `git var GIT_AUTHOR_IDENT` and `git var GIT_COMMITTER_IDENT` and reads only their exit codes (0 set, 128 missing; anything else is an error): git decides, nothing is parsed, and both are checked because either can be missing alone. A failed check means no hint, never a refused commit.
> - **`MERGE_MSG` through `git rev-parse --git-path`.** The path comes from git, so worktrees and a `.git` file work; the file is the one thing GitKit reads directly here, and only as the message to prefill.
> - **Comment stripping.** `GitCommentStripper`, pure, drops the comment lines from `MERGE_MSG` by `core.commentChar`, read with `git config -z --get-regexp` (it covers the alias `core.commentString`, last value wins), never by assuming `#`.
> - **`lastCommit`.** One `git log` with a NUL-separated format, parsed by the pure `GitLastCommitParser`; `nil` on an unborn branch. It feeds the amend card and the prefill.
> - **Stale-amend refusal.** `commit()` re-reads `lastCommit` before amending. If `HEAD` moved after the confirmation nothing is amended, the toggle turns off, the text stays and the card says so: the user confirmed one commit and must not silently replace another.
> - **⌘↩ is not a menu key.** A menu key equivalent would take ⌘↩ from the cards (each confirms with it), the editor and the terminal. `ShortcutKeyCatcher`, a view behind the commit area and another behind the Changes list, answers `performKeyEquivalent` only while its field or list has focus and passes it on everywhere else; the key stays in `ShortcutRegistry` (`.commit`) and Settings > Keymap, and Git > Commit… has no key.
