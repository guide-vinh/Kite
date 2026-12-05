# Diff tabs are remembered with the file tabs, in their place and pane
- **Date:** 2026-12-05
- **Author:** Lead (PO full authority 2026-11-24), PLAN-021 track 2 (RELAUNCH); recorded by the Peer

- **Context:** ADR 0039 kept diff tabs out of `AppSettings.editorOpenTabs`, so after any relaunch (an update
  relaunch included) a diff the PO was reading in the right-hand pane was gone and the split came back unsplit
  (`EditorTabsViewModel+PaneRestore`, `+Restore`). PLAN-021 asks that an update keep the PO's work, diff tabs per split
  pane included.
- **Decision:** `EditorTabRecord.diff` (`EditorDiffTabRecord`: the repository path's exact bytes, a staged rename's
  source bytes, the side `unstaged`/`staged`/`untracked`/`conflicted`, the repository URL) marks a diff tab's entry;
  file tabs are written as before (no `diff` key). `persist()` writes file and diff tabs in strip order with their pane
  and preview flag, and remembers an active diff tab as active. Restore keeps a diff entry without a file check (a
  deletion has a diff), asks `resolveDiffService` (set by `WorkspaceViewModel`: `resolveGitServices()`) only when a
  diff was remembered and git is not connected yet, and drops diff entries when git is unavailable. Restored diff tabs
  are unloaded (`makeDiffTab`) and load when first shown; the next status moves them to the side that now lists the
  file (ADR 0039 "following the file"). A "This session" diff is not remembered: its trees belong to the session.
- **Alternatives considered:** restoring file tabs first and inserting diff tabs once git connects — rejected: the
  panes and the active tab would be settled twice and the strip could jump. Remembering session diffs — rejected:
  their baseline is a snapshot of one agent session.
- **Consequences:** a project with remembered diff tabs restores its tabs after the shell environment and git are
  ready (projects without diff tabs are unchanged). An older Kite reading a newer record opens a diff entry's file as
  a file tab (it ignores the unknown key). Supersedes the "not remembered" rule of ADR 0039.
