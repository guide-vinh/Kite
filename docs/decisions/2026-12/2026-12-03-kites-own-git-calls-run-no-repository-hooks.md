# Kite's own git calls run no repository hooks; only commands the user starts keep them
- **Date:** 2026-12-03
- **Author:** Peer on SECFIX2 (read-only security review of 2026-12-03, finding F1), under the PO's full authority of
  2026-11-24

- **Context:** The review reproduced (git 2.56) that the session snapshot's
  `git --literal-pathspecs add --pathspec-from-file=- --pathspec-file-nul` into its private `GIT_INDEX_FILE` runs
  `.git/hooks/post-index-change`, and any hook under a `core.hooksPath` the repository's own config sets. The snapshot
  starts by itself when an AI session starts (`TerminalTabsViewModel+SessionBaseline`), so opening a folder and
  starting a session ran a command the folder chose. `GitCommandRunner` only overrode `core.fsmonitor`. This corrects
  [2026-12-02 repository-filters-never-run-on-their-own](2026-12-02-repository-filters-never-run-on-their-own.md),
  whose sentence "hooks do not run on status/diff/add" is wrong for `add` (any command that writes an index runs
  `post-index-change`; ref writes run `reference-transaction`). That record stays as written. CLAUDE.md §6.
- **Decision:** `GitCommandRunner.globalOptions` is now `-c core.fsmonitor=false -c core.hooksPath=/dev/null`
  (`hooksDisabledOptions`; git looks for `<hooksPath>/<name>`, which cannot exist under the null device; `-c` is
  passed on to the git processes started in submodules through `GIT_CONFIG_PARAMETERS`). It is the default of
  `GitCommandRunner.run`; only a call with `runsRepositoryHooks: true` gets `fsmonitorOptions` alone. Audit of every
  GitKit call site:
  - **User-initiated, hooks kept (as git in a terminal):** `CLIGitCommitService.commit` (`git commit`),
    `CLIGitIndexService` stage / unstage / stage all / unstage all / discard (`add`, `restore`, `reset`, `rm --cached`),
    `CLIGitBranchService` switch, stash-and-switch (`stash push`, `switch`) and create (`switch -c`, `branch`),
    `CLIGitWorktreeService` add (`worktree add`) and remove (`worktree remove`).
  - **Automatic or read-only, hooks off:** everything else — `RepositoryProbe`, status, diff and diff sizes, the
    session snapshot (`rev-parse`, both `add`s, `ls-files`, `write-tree`, `diff-tree`), `RepositoryFilterGuard`,
    `CLIIgnoreChecker`, `GitLsFilesEnumerator`, `GitGrepContentSearcher`, branch list, ref queries, `check-ref-format`,
    `SwitchConflictFinder`, worktree list / status / merge-base / rev-list, the commit sheet's queries (`log`, `var`,
    `config`, `diff --cached --quiet`), the worktree base record (`git config branch.<b>.kiteBase`, written by Kite
    after the user's add) and `git clean` (runs no hook; left at the safe default).
  Tests: `GitRepositoryHookTests` (real git, temp repositories; a control shows plain `git add` runs the hook first)
  — the snapshot with hooks in `.git/hooks` and under a repository-set `core.hooksPath`, status / diff / branch list /
  ignore check / last commit, and the user's stage and commit still running `post-index-change`, `pre-commit` and
  `post-commit`; the invocation tests pin which calls carry the override.
- **Alternatives considered:** `GIT_CONFIG_COUNT` entries as `RepositoryFilterGuard` uses: needed there for names
  containing `=`; `core.hooksPath` is a fixed key, and `-c` needs no guard round-trip. An empty temp folder as
  `core.hooksPath`: a path to create and clean up per call for the same effect. Turning hooks off for the user's
  commit too: breaks pre-commit checks the user relies on (a commit from Kite would skip what one in the terminal
  runs). Opt-in per call (`runsRepositoryHooks: false` as the exception): a new call site would run hooks by default.
- **Consequences:** No hook runs unless the user clicked Commit, Stage/Unstage/Discard, Switch/Stash or a worktree
  add/remove. A new GitKit call that should run hooks must say so (`runsRepositoryHooks: true`) and be a user action.
  A hook that keeps external state in sync with the index (rare; `post-index-change` users such as some VFS tools) is
  not told about the snapshot's private index, which is intended: that index is a temp copy.
