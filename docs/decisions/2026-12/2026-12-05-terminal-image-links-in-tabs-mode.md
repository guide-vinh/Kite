# An image path clicked in an editor-area terminal opens as an editor tab
- **Date:** 2026-12-05
- **Author:** Supervisor (PO full authority 2026-11-24), PO bug report "ở mode terminal mà file tab thì click vào link
  hình không xem được"; recorded by the imglink Peer

- **Context:** G11 shows a clicked image path (⌘-click, the IMAGECLICK plain click, the context menu's Open Image,
  Open Last Image) in the terminal's image viewer. That viewer is a pane over the bottom terminal panel
  (`TerminalImageViewerPane` in `TerminalPanelView`). In Tabs mode (ADR 2026-12-04 terminal-layout-mode) the panel is
  hidden, so the viewer opened where nobody could see it, and the click seemed to do nothing. A terminal moved to the
  editor area in Split mode had the same problem: its image showed over the panel's terminal.
- **Decision:** `WorkspaceViewModel.showTerminalImage` checks the requesting session's tab. If the tab
  `isInEditorArea`, the image opens through `select(_:)`, the single-click rule that file links already use: the
  editor's image preview (FR-EDIT-38) as the active tab of the focused pane. That is the terminal's own pane, because
  the click gave the terminal the keyboard. A missing file opens a tab with the "not found" notice. Open Last Image
  from an editor-area terminal opens the newest printed image the same way, and does nothing when there is none.
  Terminals in the panel keep the viewer. Quick Look of an existing file still goes to the system panel.
- **Alternatives considered:** Draw the viewer pane over the editor-area terminal as well. That keeps ←/→ through the
  printed images, but it needs a second host for the one viewer and a rule for which host shows it. Rejected: the PO
  asked for the image as a tab next to the file tabs. Show the panel when an image is clicked: rejected, Tabs mode
  exists to keep the panel hidden.
- **Consequences:** From an editor-area terminal there is no ←/→ through the other printed images; that stays a
  panel-viewer feature. Open Last Image with no printed image gives no feedback in Tabs mode. The image tab follows
  "Use preview tab" like any single click. Live check IL.tabs covers the click in Tabs and Split mode.
