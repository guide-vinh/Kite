# Moving an editor or terminal tab to another window is not supported (AUDIT3 MW4 closed, not a defect)
- **Date:** 2026-12-05
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the BASICS Peer

- **Context:** AUDIT3 MW4 (docs/slp/handoff/work/audit3/MATRIX.md) found by code reading that a tab cannot be dragged
  to another window: `TabStripDropDelegate` accepts only drops from its own window's strip.
- **Decision:** Not a defect. Every editor and terminal tab belongs to one project's workspace
  (`WorkspaceViewModel`: its root, git, file watcher, terminal environment and restore state), and a window shows
  projects, not loose tabs. A tab moved to another window would leave its project. To see a project's tabs in another
  window, open that project there (Settings > General > Open projects in: New window). Within a window a tab moves
  between the two panes (`TabStripDropDelegate`, `EditorEdgeDropDelegate`).
- **Alternatives considered:** Cross-window tab drags that move the tab's project with it: rejected; the rail already
  moves projects, and a drag that changes which window owns a whole project from one tab is surprising. Cross-project
  tab moves: rejected; a file or shell of one project in another project's window breaks its git and restore state.
- **Consequences:** MW4 is closed in the AUDIT3 matrix. A drop from another window's strip stays refused.
