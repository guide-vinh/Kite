# Image zoom and the terminal image viewer are not remembered across a relaunch
- **Date:** 2026-12-05
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the STATEFIX Peer

- **Context:** The CROSSMODE state inventory (`docs/slp/reports/2026-12-05-crossmode.md`) lists an image tab's zoom
  (`ImagePreviewViewModel.swift:15`) and the terminal image viewer (`TerminalImageViewerViewModel.swift:15-20`) as
  forgotten with no stated reason.
- **Decision:** Not saved, by design: the zoom is a transient view setting, and an image tab reopens fitted to its
  pane, whose size may have changed since. The terminal image viewer is a transient overlay over a terminal's output;
  it is closed after a relaunch. The image tab itself is remembered (`editor.openTabs`).
- **Alternatives considered:** Remembering the zoom per image tab: rejected, a remembered zoom on a pane of another
  size shows a crop the user did not choose; fit is the predictable start.
- **Consequences:** After a relaunch image tabs show fitted and no image viewer is open. Nothing to migrate.
