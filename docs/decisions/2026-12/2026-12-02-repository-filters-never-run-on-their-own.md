# Kite's own git calls switch off the filter drivers a repository configures itself
- **Date:** 2026-12-02
- **Author:** Peer on SECFIX (pre-public security review finding 1), under the PO's full authority of 2026-11-24

- **Context:** Opening a folder ran code from its `.git/config`. A repository with `[filter "x"] clean = sh -c '…'`
  plus a `.gitattributes` line `* filter=x` makes git run that command on every stat-dirty file during Kite's
  background `git status`, the diff view and the session snapshot's `git add`. Only `core.fsmonitor` was overridden.
  CLAUDE.md §6 (safety); the existing rule "opening a folder must never run a command the folder configures".
  Measured on git 2.56: an empty `clean`/`smudge`/`process` plus `required=false` stops the command and passes the
  content through; the overrides reach the `git` processes git starts in submodules; `git add -u` and `git status`
  descend into every populated submodule, which then uses the submodule's own config.
- **Decision:** `RepositoryFilterGuard` (GitKit) reads the filter keys with
  `git config --show-scope -z --get-regexp '^filter\.'` (runs nothing) in the repository and, through
  `git ls-files -z --stage` (mode 160000 entries whose `.git` exists), in every populated submodule, nested ones
  included, up to `GitKitLimits.filterGuardMaxRepositories` (64; more fails the command instead of running it
  unchecked). Every driver with a key in a repository-controlled scope (anything but `system`, `global`, `command`)
  whose value is not the standard Git LFS one is overridden with `clean=`, `smudge=`, `process=`, `required=false` through `GIT_CONFIG_COUNT` /
  `GIT_CONFIG_KEY_n` / `GIT_CONFIG_VALUE_n` (numbered after any the user's shell already sets; unlike `-c`, a name
  containing `=` is passed exactly). Applied to: `CLIGitService.status`, `CLIGitDiffService.diff` for the unstaged and
  untracked sides, the snapshot's `git add` (both), the status before a failed switch's conflict report
  (`SwitchConflictFinder`) and the worktree removal check. Other config that runs commands was checked for the
  commands Kite runs: `diff.external` and `diff.<driver>.textconv` are already off (`--no-ext-diff --no-textconv` in the
  diff view and grep; `diff-tree`, `diff --name-only` and `diff --quiet` print no patch); `core.pager` never runs
  (stdout is a pipe); `core.askPass` / `credential.helper` / `core.sshCommand` only run for network commands, which
  Kite does not run (and `GIT_TERMINAL_PROMPT=0`); hooks do not run on status/diff/add.
  Standard Git LFS stays on (Supervisor review): a repository-scoped key is accepted only when its value is exactly
  `clean = git-lfs clean -- %f`, `smudge = git-lfs smudge -- %f`, `process = git-lfs filter-process` or `required =
  true|false` (`GitFilterConfig.standardLFSValues`, under any driver name); one other key or value of that driver
  (e.g. a changed `filter.lfs.clean`) switches the whole driver off. Those values run `git-lfs` from the user's own
  `PATH`.
- **Alternatives considered:** `--ignore-submodules=dirty` on status instead of reading submodule configs: hides
  uncommitted work inside submodules, and `git add -u` has no such option (it always descends). `--attr-source` / an
  attributes override: `$GIT_DIR/info/attributes` still wins and is repository-controlled. Parsing config files in
  Swift: includes and `includeIf` make it fragile. Switching off global filters too: breaks Git LFS installed the
  usual way and would write large raw blobs into snapshots.
- **Consequences:** Two extra short git processes per guarded call (plus two per populated submodule); about 25 ms for
  a 50k-file index. Commands the user starts (stage, commit, switch, stash, worktree add, discard) keep the
  repository's filters and hooks, exactly as git in a terminal — that is the user's explicit action. A repository
  whose `.git/config` holds a non-standard LFS driver loses it in Kite's background calls (stat-dirty LFS files show
  as modified, a snapshot stores raw content); a standard one keeps working. A `PATH` with a relative entry (`.`)
  would let a folder's own `git-lfs` run under the standard values — Kite does not add one. A config change between the
  guard's read and the command is not covered (a static checkout cannot do that).
