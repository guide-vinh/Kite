# A one-time trust step per repository before a user-started git action that would run the repository's own code
- **Date:** 2026-12-03
- **Author:** Supervisor (security review of 2026-12-03, finding F2, medium), under the PO's full authority of
  2026-11-24; recorded by the Peer on GITTRUST

- **Context:** [2026-12-03 kites-own-git-calls-run-no-repository-hooks](2026-12-03-kites-own-git-calls-run-no-repository-hooks.md)
  turned hooks off for every git call Kite makes on its own and kept them for the actions the user starts: commit,
  stage / unstage / discard, switch, stash and switch, branch create, worktree add / remove. Those still run the
  repository's hooks, a `commit.gpgSign` signing program, and merge / filter / diff drivers the repository's own config
  names. That is git's normal behaviour, but a GUI user clicking Stage in a downloaded repository may not expect it to
  run code that came with the folder. CLAUDE.md §6 (safety).
- **Decision:** Before such an action, Kite looks for code the repository chose itself, without running any of it:
  `CLIRepositoryCodeInspector` (GitKit, protocol `RepositoryCodeInspecting` in CoreKit) runs `git rev-parse
  --path-format=absolute --show-toplevel --git-common-dir` and `git config --show-scope -z --get-regexp` for
  `core.hooksPath`, `gpg.program`, `gpg.<format>.program`, `gpg.ssh.defaultKeyCommand`, `merge.<d>.driver`,
  `filter.<d>.clean|smudge|process`, `diff.<d>.textconv|command` (both with Kite's defaults: no hooks, no fsmonitor;
  `git config` and `rev-parse` run no filter), then lists the hooks folder (`<common dir>/hooks`, or the folder a
  repository-set `core.hooksPath` names, relative to the worktree top, `~/` expanded): executable regular files, links
  followed, not `*.sample`; each hook gets a `contentDigest` (`RepositoryHookFiles.digest`: `sha256:` of its bytes,
  read only, up to `GitKitLimits.hookDigestMaxBytes` = 1 MiB; a larger file `size:<bytes>:mtime:<seconds>`;
  `unreadable` when it cannot be read). Only repository scopes count (`GitFilterConfig.trustedScopes` — system,
  global, command —
  are the user's; Kite's own `-c core.hooksPath=/dev/null` is command scope); the user's own `core.hooksPath` means the
  repository's hooks folder does not run, so nothing is listed; a standard Git LFS filter value is not listed (as in
  the filter guard); an empty value runs nothing and is not listed. The result, `RepositoryCodeReport` (items, the git
  common folder as `repositoryID`, a SHA-256 `fingerprint` of each item's kind, name, value and content digest), goes to
  `RepositoryTrustGate` (App), which asks `RepositoryTrustViewModel` only when the report is not empty. The sheet
  (`RepositoryTrustSheet`, in the window the action came from via `RepositoryTrustDialog`) says "This repository runs
  its own code on <action>", lists hooks by name and keys with their values (home as `~`, at most
  `Limits.repositoryTrustListedItems`), and offers Cancel (Esc), "Trust and Continue" (Return) and — only when every
  item is a hook or the hooks folder — "Run Without Repository Hooks". Trust is stored in
  `AppSettings.trustedRepositories` (`git.trustedRepositories`: common folder → fingerprint), so all worktrees of a
  repository share it and any change to the list, or to a hook's content (Supervisor review), asks again; Cancel and
  the hookless run are remembered for nothing.
  "Run Without Repository Hooks" uses each service's new `withoutRepositoryHooks()` (GitKit: a `GitCommandRunner`
  copy that puts `-c core.hooksPath=/dev/null` on every call, `runsRepositoryHooks: true` included). Call sites: the
  Changes panel's queue (asked before the optimistic row move; a discard of untracked files alone runs no git and is
  not asked), the commit area, the branch popup (Cancel closes it), New AI Session in New Worktree… (asked before the
  name sheet), Remove Worktree… (asked after the removal check and before the first dialog that can remove; never for
  the main or a locked worktree). Tests: `RepositoryCodeInspectorTests`, `RepositoryCodeConfigTests`,
  `GitHooklessActionTests` (real git; hooks that write marker files; the standard service as the control),
  `RepositoryTrustViewModelTests`, `RepositoryTrustFlowTests`, `RepositoryTrustTextTests`; renders
  `RepositoryTrustSnapshotTests` (`.rendering`).
- **Alternatives considered:** Turning hooks off for user actions too: breaks the pre-commit checks users rely on (see
  the hooks ADR). A Settings switch instead of a per-repository question: one decision for every folder, including
  downloaded ones. A per-call `hooks:` parameter on every protocol method: over a hundred call sites and fakes for the
  same
  effect as `withoutRepositoryHooks()`. Remembering by repository path only: a hook added later would run unasked.
  Asking inside the worktree name sheet or after the removal alert: SwiftUI cannot present a sheet over a sheet or
  while an alert dismisses, so the question comes before those dialogs. Fingerprinting hook names only (first version):
  a hook edited in place would run unasked; rejected in the Supervisor review — a user editing their own hook is asked
  again, which is the intended cost.
- **Consequences:** A repository with no hook and no such key never sees the sheet; one that has them is asked once
  per change of that list. Each user-started action costs one `rev-parse`, one `git config` and one folder listing
  before it runs (a few milliseconds; the Changes panel's row moves after it). Not covered: a hook over the cap
  rewritten
  with the same size and modification time; a hook that runs other files of the repository (only the hook file itself
  is hashed); code in submodules' own config or hooks (Kite's actions do not recurse
  into submodules); `include.path` files are read by git and show as the including scope, so a repository include is
  listed; keys outside the list above (e.g. `core.editor`, `sequence.editor`, which these actions do not open). The
  trust list grows with each trusted repository; a removed repository's entry stays (a path and a hash, no content).
  Needs a live check: the sheet over the branch popup and right after the discard confirmation.
