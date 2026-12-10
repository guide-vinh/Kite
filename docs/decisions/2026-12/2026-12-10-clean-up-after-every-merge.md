# A git hook cleans up worktrees, branches and DerivedData after every merge into main
- **Date:** 2026-12-10
- **Author:** Supervisor (PO full authority 2026-11-24), brief CLEANHOOK; recorded by Peer CLEANHOOK

- **Context:** CLAUDE.md §9.9 and the PO's standing order: after a merge into main, that branch's worktree, branch and
  DerivedData must go. PO: "em phải làm hook để không phải quên việc này". The only tool was the untracked
  build/tools/clean-merged-worktrees.sh, run by hand, which left DerivedData of gate runs and gate-local leftovers.
- **Decision:** Tracked `scripts/clean-merged.sh [-n] [--into <branch>]` removes, in the main checkout: worktrees under
  .claude/worktrees/ whose branch is in main, with no file differing from main and nothing changed in the last 60
  minutes, with their branch and DerivedData; the DerivedData of .claude/worktrees/<name> folders already gone;
  build/gate-local/<sha> leftovers of gates that are not running; the DerivedData (<sha>-<hash>) of gates whose commit
  is in main and that are not running. A gate counts as running while a heavy-slot owner file names its sha with a live
  pid, a process command line holds its sha, or a file in its worktree or DerivedData changed in the last 60 minutes.
  A DerivedData folder is removed only when its name is exactly scripts/derived-data-path.sh's name for that path, so
  the main checkout's own cache and look-alikes stay; deletion is refused outside Kite-DerivedData and build/gate-local.
  Each removal goes to build/logs/clean-merged.log; one run at a time (build/clean-merged.lock).
  `scripts/clean-merged-start.sh` starts it detached (own session, build/logs/clean-merged-hook.log), only in the main
  checkout while on main and unless `git config kite.cleanHook false`; `scripts/git-hooks/post-merge` calls it after
  every merge or pull, and `scripts/git-hooks/pre-push` after a push that updates main and passed the gate guard.
  Both hooks always return at once; the post-merge hook exits 0, the pre-push hook keeps the guard's status.
  Self-test: scripts/test-clean-merged.sh in `make test-ci-scripts`.
- **Alternatives considered:** A Claude Code hook (settings.json): misses merges made in a terminal. Running the
  cleanup in the foreground of the hook: a slow `find` over a large DerivedData would hold up the merge. Removing gate
  DerivedData of commits not in main: kept, the brief limits it to merged commits (a branch re-gated soon reuses
  nothing, but the rule stays narrow). Deleting by name pattern alone: rejected, a pattern can hit the main checkout's
  cache or another tool's folder.
- **Consequences:** `make hooks` (already run by `make generate`) installs it; clones without it keep working. A
  worktree merged less than 60 minutes after its last edit stays until the next merge, pull or main push (or a manual
  run). build/tools/clean-merged-worktrees.sh is superseded. Watch build/logs/clean-merged-hook.log after merges.
