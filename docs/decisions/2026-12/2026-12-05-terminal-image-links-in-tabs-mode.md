# An image path clicked in an editor-area terminal opens the image viewer as an editor tab
- **Date:** 2026-12-05
- **Author:** Supervisor (PO full authority 2026-11-24), PO bug report "ở mode terminal mà file tab thì click vào link
  hình không xem được" and PO lesson "every feature must work in every layout"; recorded by the imglink Peer

- **Context:** G11 shows a clicked image path (⌘-click, the IMAGECLICK plain click, the context menu's Open Image,
  Open Last Image) in the terminal's image viewer. That viewer is a pane over the bottom terminal panel
  (`TerminalImageViewerPane` in `TerminalPanelView`). In Tabs mode (ADR 2026-12-04 terminal-layout-mode) the panel is
  hidden, so the viewer opened where nobody could see it, and the click seemed to do nothing. A terminal moved to the
  editor area in Split mode had the same problem: its image showed over the panel's terminal.
- **Decision:** `WorkspaceViewModel.showTerminalImage` and `openLastTerminalImage` check the requesting terminal's
  tab. If the tab `isInEditorArea`, they use a second viewer, `tabImageViewer`, and show it as an image viewer tab
  (`EditorTab.imageViewer`, `EditorTabsViewModel+ImageViewer`). That tab becomes the active tab of the focused pane,
  which is the terminal's own pane, because the click gave the terminal the keyboard. There is at most one such tab
  per window, and later clicks reuse it. The tab draws the same `TerminalImageViewerView` as the panel, so Tabs mode
  matches Split mode:
  - ← / → and Previous / Next step through the images that terminal printed;
  - a missing file and "no image printed" show the same messages;
  - Esc or Close closes the viewer, and closing the viewer closes its tab (and the reverse);
  - the chip names the shown image.
  The tab is not a file tab: it is not remembered, has no path bar and does not move the tree selection. Terminals in
  the panel keep the panel's viewer. Quick Look of an existing file still goes to the system panel.
- **Alternatives considered:**
  - Open the image as a plain image preview file tab through `select(_:)`. This was the first fix on this branch.
    Rejected: it lost ← / → and the viewer's messages, so Tabs mode did less than Split mode.
  - Draw the viewer pane over the editor-area terminal. Rejected: the PO asked for the image as a tab next to the
    file tabs.
  - Show the panel when an image is clicked. Rejected: Tabs mode exists to keep the panel hidden.
- **Consequences:** Two viewer instances per window, one for the panel and one for the tab. Live check TT.imagelink
  covers both modes, stepping, closing and the "no image" message. It runs in the background through the copy's hook,
  and in the idle window and on the hosted runner (live-pointer.yml) as a real ⌘-click.
