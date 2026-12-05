# Remember the editor area's maximize per project across relaunch
- **Date:** 2026-12-05
- **Author:** Peer maxrestore (Supervisor brief MAXRESTORE, PO bug report 2026-12-05); recorded by Peer maxrestore

- **Context:** PO: a terminal tab maximized in Tabs mode came back un-maximized after the update relaunch with
  auto-resume. Only the bottom panel's Maximize Terminal was remembered (`AppSettings.terminalMaximizedProjects`);
  the editor area's maximize (`ToolWindowsViewModel+EditorMaximize`, pane `.editor`) was documented as not remembered.
- **Decision:** a second typed key `AppSettings.editorMaximizedProjects` (`toolWindows.editorMaximized`), written on
  every maximize / restore toggle (`ToolWindowsViewModel.remember(_:)`; a project is listed for one pane at most).
  The editor maximize is not applied in `init` like the panel's: it waits for the project's first terminals to settle
  and applies once the restored editor-area terminals are in the strip (`WorkspaceViewModel+TerminalTabs`,
  `applyRememberedEditorMaximize(hasTerminalTab:)`). When no terminal tab is in the strip then (none remembered,
  Restore terminal tabs off, a tab opened before the restore), the window opens in the stored layout and the project is
  forgotten (`TerminalTabsViewModel.onFirstTabsSettledOutsideEditorArea`). Live check `TT.maxrestore`.
- **Alternatives considered:** one key holding the pane per project (a record type): rejected, it would migrate the
  existing panel key for no gain. Applying in `init` as the panel does: rejected, the editor area would be maximized
  over "No file open" until the terminals arrive, and stay maximized over nothing when none comes back. Restoring
  macOS full screen: not done here; project windows are not restorable (`isRestorable = false`) and their record has
  no full-screen flag; a separate follow-up.
- **Consequences:** quit, crash and update relaunch all restore the editor maximize (the key is written at toggle
  time). A window whose editor area was maximized over a file tab comes back maximized only when a terminal tab is
  also restored.
