# Step 29B merged: git UI (branch popup, Changes, commit, diff tabs)
- **Date:** 2026-11-07
- **Author:** Not recorded.

- **Decision:** Merged step 29B (ADR 0037, ADR 0039, amendments to ADR 0010).
  - The branch under the project name is one button with a searchable popup: switch, create, and "Stash and switch" behind a confirmation.
  - Changes: staging, discard behind a confirmation, untracked files to the Trash.
  - Commit: 50/72 counter, ⌘↩, Amend behind a confirmation every time, no Undo, toast and line on success, `MERGE_MSG` prefill, identity hint, hook output verbatim and never parsed or logged.
  - Diff tabs: an `EditorTab` with `diff` set, not persisted; AppKit line view in EditorKit; unified and split; ⌥↓ / ⌥↑ in both presets; 20,000 lines with a longest main-thread gap of 4.9 ms.
- **Rules added:** `PopupGeometry.room` is the one height rule for anchored cards too. One card at a time; a running switch or stash keeps its card and every opener waits, so only Esc or Cancel stops git. A stale amend is refused.
- **Merge with step 31:** 28 of 60 minimum-window cases overflowed after the merge; all pass now.
- **Spec deviations:** listed in `docs/slp/reviews/29B-git-ui.md`.
- **Safety incident:** a Peer's test wrote to the system find pasteboard; its earlier value is lost. Tests now save and restore it.
- **⌘W after the find bar:** leaving the find bar for the Changes list or commit field kept `isEditorFocused` true, so ⌘W closed the diff tab. Fixed in `d00738a`, hosted tests only.
- **Open:** nothing checked live; the live check of 2026-11-07 could not run because the Mac was locked, so all stories are on the user's live list. Waiting for the user: toast and success line repeat each other; split find searches one column; ⌘W from the Changes list closes the project window (existing `CloseCommandRouter` rule). See the review's "Open for the Supervisor".
- **Supervisor clean gate on main `0c033ec`:** exit 0. App 2074, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 215, FileSystemKit 160, CoreKit 93, ProcessKit 74. 0 restarts.
