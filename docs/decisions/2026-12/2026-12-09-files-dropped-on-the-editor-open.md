# Files dropped on the editor area, a tab strip or Welcome open
- **Date:** 2026-12-09
- **Author:** Supervisor (brief DROPOPEN); details marked (Peer) by the dropopen Peer

- **Context:** Only the terminal and the Files tree took files. Dropped on code, a file's
  path was inserted into the open document, which was left with unsaved changes (hosted run 48132098258); the empty
  editor area, a diff and a tab strip refused files, and Welcome took a file only to open nothing.
- **Decision:**
  - A file dropped on an editor pane or its tab strip opens in a permanent tab in that pane. Several files all open, the
    last one active. The file is neither copied nor moved. A row of the Files tree opens the same way.
  - It opens in the project it was dropped on, also when another open project holds it (Peer): the person chose the place.
    File > Open File... still goes to the project that holds the file.
  - A file whose tab is in the other pane moves to the pane it was dropped on (Peer): a file has one tab.
  - A folder opens as a project, after the files of the same drop (Peer).
  - The window dropped on counts as the current one, also while another app is active (Peer).
  - Welcome: a folder as before, now each of several (Peer); a file in the open project that holds it, else in its own
    project, as from Finder (Peer).
  - Opening waits for the end of the drag, with the tree's mechanism, now shared (`WorkAfterDrag`; ADR 2026-12-08
    files-dropped-on-the-tree-are-copied).
  - The area is an AppKit view that clicks pass through, in front of the whole pane: the editor's text view takes files
    itself, and SwiftUI registers the strip's `onDrop` for every kind of item, so an area behind the strip never got the
    files (hosted run 48138146656). Over a terminal tab it covers the strip only (Peer).
- **Alternatives considered:**
  - SwiftUI's `onDrop`: reports no end of the drag.
  - Taking file types away from the editor's text view: the diff, preview and empty views would still need an area.
- **Consequences:** Drags that carry file promises instead of files (Mail, Photos) are not taken. A file can no longer be
  dropped into the editor's text.
