# 01 — Product

Spec version 1.0 (Phase 1), 2026-10-29. Index: [README.md](README.md).

## Vision

Kite (a working name) is a **lightweight, native macOS Agent Development Environment (ADE)**: a home for Claude Code
and Codex sessions running in its terminal. Its main user is the agent session and the person supervising it: many
sessions at once, which one needs you, what each changed, its context, and handing work between sessions. It has a
fast terminal, git review and commit, a file tree, and a light editor kept for review and quick fixes. It stays
small and fast (sources: `CLAUDE.md §1`, "Kite is an ADE" in
`docs/decisions/2026-11/2026-11-24-pol2-codex-pill-mark-run-rows-answer-the.md`).

## Target users

Developers on macOS who do most of their work through AI agents in a terminal (Claude Code, Codex) and want to run
and watch several sessions, review and commit what the agents changed, and resume them, in one small native app.

## Goals

| Goal | Source |
|---|---|
| Run and supervise many agent sessions: state, needs you, context, one click to the session. | DECISIONS 2026-11-24 |
| Review what an agent changed, and commit it, without leaving Kite. | DECISIONS 2026-11-24 |
| Open a project folder and work in it: file tree, terminal, git changes. | `CLAUDE.md §1`, `PROMPT-phase1.md` "Goal of Phase 1" |
| The terminal uses the user's real login-shell environment (nvm, Homebrew, …), so `node`, `claude` and `git` resolve as in Terminal.app. | `CLAUDE.md §4`, `PROMPT-phase1.md` "Acceptance criteria" |
| Stay fast: cold launch < 1 s, lazy tree that handles 50k files, debounced live updates. | `CLAUDE.md §7` |
| Be safe: no network calls, no telemetry, no destructive git operation without an explicit confirmed user action. | `CLAUDE.md §5`, `§6` |
| Native look in light and dark mode, English and Vietnamese UI. | `CLAUDE.md §4`, `§11` |

## Non-goals

**Never (product non-goals, `CLAUDE.md §1`):** LSP, refactoring, a debugger, a plugin system, indexing.
**Not pursued (DECISIONS 2026-11-24):** code-authoring features in the editor (navigation, outline, bookmarks,
replace in files, rich editing). The editor gets fixes only when a defect blocks review. Calling model APIs or any
network service: agents run as the user's own CLI tools; Kite only reads their local files.

**Not in Phase 1 (`PROMPT-phase1.md` "Scope — OUT", minus the user's additions below):** a diff view, staging and
commit, search, Claude Code IDE integration.

**Scope additions after `PROMPT-phase1.md` (user decisions):** app themes with a Settings window (ADR
[0024](../decisions/0024-themes-as-namespaced-asset-colors.md), `docs/DECISIONS.md` 2026-10-30 "Themes: scope
added; user decisions") and the code viewer/editor in `EditorKit` (ADR
[0025](../decisions/0025-text-file-service.md), `docs/DECISIONS.md` 2026-10-30 "Scope added by the user: tree
context menu and code editor") are in scope.

## Glossary

| Term | Meaning in Kite |
|---|---|
| **Project** | A folder the user opened. Kite validates it and keeps it as a canonical URL (standardized, symlinks resolved): `App/Models/Projects/Project.swift`. |
| **Recent projects** | Up to `Limits.maxRecentProjects` (10) project folders, most recent first, persisted in Settings. A folder that no longer exists is shown as missing, not removed. |
| **Workspace** | The content of one project window: sidebar, main area, bottom panel, and the services that feed them (`WorkspaceViewModel`). Each open project has its own workspace (`WorkspaceRegistry`, one per canonical folder URL). A project window holds one or more projects (its rail tiles, the rail being app-wide) and shows the active one; a project is never in two windows. Opening another project adds it to the current window as its active project by default (Settings → General → "Open projects in": Current window / New window; brief 42c, FR-PRJ-10). Until step 42c each project had its own window (ADR 0023). |
| **Welcome screen** | The Welcome window, shown when no project window is open (at launch with nothing to restore, and after the last project window closes): Open Folder… and the recent projects. |
| **Pane** | One of the three resizable areas of the workspace: the **sidebar** (left), the **main area** (top right) and the **bottom panel** (terminal). |
| **Tree / file tree** | The sidebar's "Files" view. It lists the project lazily, one folder level at a time. |
| **Loaded folder** | A tree folder whose children have been listed at least once. Only loaded folders are listed again on file system events. |
| **Changes** | The sidebar's git view (the "Changes" tab). It is read-only and shows the branch, ahead/behind, the operation in progress, and the files grouped as Conflicted, Staged, Changes (unstaged) and Untracked. |
| **Porcelain v2** | The machine-readable format of `git status --porcelain=v2 -z --branch`. It is NUL-separated, and its paths are never quoted. Kite parses only this format, never human-readable git output. |
| **Ahead / behind** | Number of commits the local branch is ahead of, or behind, its upstream. It is shown only when an upstream exists. |
| **Detached HEAD** | HEAD points directly at a commit, not at a branch. Kite shows "Detached at" and the first 7 hex digits of the commit id. |
| **Unborn branch** | A branch with no commits yet, for example in a freshly `git init`-ed repository. Kite shows "<branch> — No commits yet". |
| **Merge / rebase in progress** | A merge or rebase stopped in the repository (`MERGE_HEAD`, `rebase-merge` or `rebase-apply` exists). Kite shows a notice. |
| **Login-shell environment** | The environment variables printed by the user's login shell run as `$SHELL -l -i -c …`. Kite captures them once at app start, so PATH includes what the rc files add. |
| **Fallback (environment)** | When the login-shell environment cannot be captured (no usable shell, timeout, failure, unparsable output), Kite uses the app's own process environment, logs a warning and shows a notice in the terminal panel. |
| **Session** | One terminal: a shell process together with the view that renders it (`TerminalSession`). |
| **Tab** | One slot of the terminal panel. It holds a session, or the error explaining why there is none. A tab keeps its position when its shell is restarted. |
| **Exit status** | How a tab's shell ended: an exit code, a signal, or unknown. It is shown in the tab with a Restart button. |
| **Composition root** | `App/Composition/AppEnvironment.swift`, the single place where services and view models are built and wired together. |
| **Kit** | A local Swift package under `Packages/`: `CoreKit`, `ProcessKit`, `GitKit`, `FileSystemKit`, `TerminalKit`. |
| **OSC 52** | A terminal escape sequence that lets a program read or write the system clipboard. Kite rejects reads and, by default, writes. |
| **Error banner** | The dismissible message at the top of the window that shows the latest error of the open project, or a project-open error. |

## Phase 1 scope (summary)

From `PROMPT-phase1.md` "Scope — IN":

1. **Project setup:** XcodeGen `project.yml`, a `Makefile` with the `CLAUDE.md §10` commands, the five kits plus
   `App/`, and the terminal library pinned by commit SHA (ADR 0002; removed 2026-12-04, TE-MIG-05).
2. **Open project:** Open Folder… (⌘O), recent projects persisted through Settings, and restoring the last project
   on launch.
3. **Shell environment:** resolve the login shell and its environment at startup, with a timeout and a fallback plus
   a logged warning.
4. **File tree:** lazy loading; sorted with folders first, then case-insensitive; a hidden-files toggle; a
   `.gitignore` toggle; live FSEvents updates with debounce.
5. **Terminal:** a terminal in the bottom panel (Kite's own engine since TE-MIG-05), started in the project root with the resolved shell and environment.
   It has tabs (⌘T to open, ⌘W to close while the terminal has focus), copy / paste / select all, resizing, and the
   exit status shown in the tab.
6. **Git panel (read-only):** branch or detached state, ahead/behind, and staged / unstaged / untracked / conflicted
   files from porcelain v2. It refreshes automatically (debounced) and shows a friendly empty state for a folder
   that is not a repository.
7. **Layout:** three resizable areas whose sizes are persisted.

The requirements are in [02-functional.md](02-functional.md) and [03-non-functional.md](03-non-functional.md). What
is verified, and what is not met, is in [06-traceability.md](06-traceability.md).

**State at the time of writing:** steps 1–7c are accepted (`docs/slp/STATE.md`). Step 8 (final review,
measurements, `make perf`, final report) has not been done.

## Roadmap: candidates only, NOT committed

The items below come from the Phase 1 "Scope — OUT" list and `CLAUDE.md §1–2`. They are **candidates**. Except the
rows marked **In scope now** (user scope additions), none of them is scheduled or approved, and none of them is
part of this spec's requirements. Any of them needs its own phase
prompt and a Supervisor decision.

| Candidate | Notes from the existing docs |
|---|---|
| Code viewer / editor | **In scope now** (user scope addition after `PROMPT-phase1.md`): `EditorKit`, ADR [0025](../decisions/0025-text-file-service.md), `docs/DECISIONS.md` 2026-10-30 "Scope added by the user" and "Step 15". Files larger than `Limits.maxEditableFileSize` open read-only with a notice (`CLAUDE.md §7`). |
| Diff view | Done (step 29B): FR-GIT-16; session diff (G2): FR-GIT-21 to FR-GIT-25. |
| Staging and commit | Done (step 29B): FR-GIT-17 to FR-GIT-20. `CLAUDE.md §5` rules apply: destructive operations only from an explicit user action with a confirmation dialog. |
| Search | Out of scope for Phase 1. Indexing is a permanent non-goal (`CLAUDE.md §1`). |
| Claude Code integration | "Claude Code IDE integration" is out of scope for Phase 1. |
| Themes | **In scope now** (user scope addition after `PROMPT-phase1.md`): six themes and a Settings window, ADR [0024](../decisions/0024-themes-as-namespaced-asset-colors.md), `docs/DECISIONS.md` 2026-10-30 "Themes: scope added; user decisions". |
| Settings UI | **In scope now** with the themes addition: a Settings window with General, Appearance and Terminal tabs (ADR [0024](../decisions/0024-themes-as-namespaced-asset-colors.md)). Anything beyond those tabs is still a candidate. |
| OSC 52 clipboard-write opt-in | Possible later Settings opt-in (`docs/DECISIONS.md` 2026-10-29 "Step 6 TerminalKit accepted"). |
