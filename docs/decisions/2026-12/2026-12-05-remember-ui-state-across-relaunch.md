# Each editor pane's active tab, the window frame, tree folders, commit draft and Run result survive a relaunch
- **Date:** 2026-12-05
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the STATEFIX Peer

- **Context:** CROSSMODE F3 (`docs/slp/reports/2026-12-05-crossmode.md`): after a relaunch the editor pane without
  the keyboard lost its active tab (it fell back to its first tab) and its body showed the window selection's Get
  Info, since a restored tab loads only on its first activation. The same report's state inventory lists UI state
  forgotten with no stated reason. UI brief checklist: anything the user set on purpose is saved by default.
- **Decision:** Saved per project (or per window, per repository), each with stale data falling back safely:
  - Each pane's active tab: `EditorTabsRecord.otherActiveIndex`; the unfocused pane's tab is loaded when it is shown
    (`EditorTabsViewModel.loadIfNeeded`). A missing or out-of-range tab falls back to the pane's first tab.
  - Window frame: `ProjectWindowRecord.frame` (Kite's own window record, next to MAXRESTORE's `isFullScreen`), written
    by `WindowFrameRecorder` after a move or resize outside full screen and not while quitting, put back before full
    screen is restored (so `FullScreenFrameKeeper` returns there). `WindowFrame.placed` keeps the window wholly on
    the screen it overlaps most; on no screen (unplugged) the system places it.
  - File tree expanded folders: `tree.expandedFolders` (`FileTreeViewModel+Expansion`), relative paths restored level
    by level; folders gone, hidden or ignored are pruned from the record.
  - Commit draft per repository root: `git.commitDrafts` (`CommitViewModel+Draft`); an amend's message and an unedited
    merge message are not drafts; a commit or an emptied field forgets it.
  - Run panel latest run and Problems: `run.latestResults` (`RunPanelViewModel+Remember`), the result only: nothing
    runs again, a run still going reads as ended without a result, problem paths are resolved again.
- **Alternatives considered:** SwiftUI or AppKit window autosave for the frame: rejected, project windows turn system
  restoration off (`ProjectWindowObserverView`) and Kite keeps one record per window already. Re-running the last task
  to rebuild Problems: rejected, a relaunch must never start a command.
- **Consequences:** Find bars and image zoom stay transient (their own ADRs). Records of earlier builds read as before
  (every new field is optional or a new key).
