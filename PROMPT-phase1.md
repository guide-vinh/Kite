# Phase 1 kickoff — paste this into Claude Code

> History: the original Phase 1 prompt. SwiftTerm was removed on 2026-12-04 (TE-MIG-05,
> `docs/decisions/2026-12/2026-12-04-remove-swiftterm.md`); Kite's own terminal engine replaced it.

Read `CLAUDE.md` fully first. All rules there are mandatory for this task.

## Plugin usage (SLP)
<!-- TODO: fill in after checking the SLP plugin's README — which commands/skills/agents
     to use for planning, implementation, review and commit. Example shape:
     - Planning: /slp:<plan-command>
     - Code review before each commit: /slp:<review-command>
     Remove this comment block once filled in. -->
Use the SLP plugin workflow for planning, implementation, review and commits.
If an SLP convention conflicts with `CLAUDE.md`, stop and ask me which one wins.

## Goal of Phase 1
A runnable macOS app with: a project folder picker, a file tree, an embedded terminal,
and a read-only git changes panel. No editor yet (selecting a file only shows its path/info).

## Scope — IN
1. **Project setup:** XcodeGen `project.yml`, `Makefile` with the commands in CLAUDE.md §10,
   local packages `CoreKit`, `ProcessKit`, `GitKit`, `FileSystemKit`, `TerminalKit`, `App`.
   SwiftTerm pinned to an exact version (tell me which version and why).
2. **Open project:** Open Folder (⌘O) + recent projects list (persisted via Settings).
3. **Shell environment:** resolve login shell + environment at startup as in CLAUDE.md §4,
   with timeout and a clear fallback + logged warning if it fails.
4. **File tree:** sidebar, lazy-loaded, sorted (folders first, case-insensitive),
   hidden files toggle, live updates via FSEvents with debounce.
5. **Terminal:** bottom panel, SwiftTerm view, starts in the project root using the
   resolved shell + environment. Multiple tabs (new ⌘T, close ⌘W when terminal focused).
   Copy/paste/select-all work; resize works; process exit is shown in the tab.
6. **Git panel (read-only):** current branch / detached state, ahead/behind,
   list of staged / unstaged / untracked / conflicted files from
   `git status --porcelain=v2 -z --branch`. Auto-refresh on file changes (debounced).
   Non-repo folder shows a friendly empty state.
7. **Layout:** three resizable areas (sidebar, main, bottom terminal) with sizes persisted.

## Scope — OUT (do not build now)
Editor, diff view, staging/commit, search, Claude Code IDE integration, settings UI
beyond what is needed above, themes.

## Acceptance criteria
- `make generate && make build && make test` succeed from a clean clone, zero warnings.
- Opening a folder with ~50k files keeps the UI responsive (tree loads lazily).
- In the terminal: `which node`, `which claude`, `git --version` resolve the same as in
  the user's normal Terminal.app. `claude` runs correctly inside the terminal.
- Creating/deleting/renaming a file from the terminal updates the file tree and the
  git panel within ~1s, without full reloads.
- GitKit parser tests cover: clean repo, untracked, staged+unstaged same file, renamed,
  deleted, conflicted, filenames with spaces/unicode, detached HEAD, no commits yet,
  non-repo folder.
- No hardcoded paths, strings, colors, or magic numbers (CLAUDE.md §4).

## Process
1. First reply with ONLY: the plan, the full file/folder tree you will create, the public
   protocols in CoreKit (signatures only), and open questions. **Wait for my approval.**
2. Then implement in this order, one commit per step, build + test after each:
   setup → ProcessKit (env resolution) → GitKit parser + tests → GitKit service →
   FileSystemKit → TerminalKit → App wiring + UI.
3. After the last step: self-review the whole diff against CLAUDE.md §3–§6 and §11,
   fix violations, then give the final report (CLAUDE.md §9.8).
