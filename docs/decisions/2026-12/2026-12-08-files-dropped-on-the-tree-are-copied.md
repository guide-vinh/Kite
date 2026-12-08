# Files dropped on the file tree are copied, never moved
- **Date:** 2026-12-08
- **Author:** Supervisor (brief TREEFILES, PO report on 0.1.14); details marked (Peer) by the treefiles Peer

- **Context:** The PO could not drag files from Finder into a project.
- **Decision:**
  - A drop copies; the source is never changed. A folder row takes the files, a file row passes them to its folder, the
    empty area to the project folder. The target is highlighted; a collapsed folder opens after
    `Timing.treeSpringOpenDelay`.
  - A taken name asks Replace, Keep Both or Cancel. Replace moves the old item to the Trash, and only once the copy is
    complete (Peer). Cancel ends the drop; copies made before it stay, and the banner counts them (Peer). "Apply to all"
    shows while more items follow (Peer).
  - A folder is never copied into itself. Replace is refused when the old item holds the one being copied. An item
    dropped on the folder it is already in stays as it is, with a message (Peer).
  - A drag that started in Kite is refused on the tree. Dragging a row onto a terminal works as before (FR-TERM-45).
  - The first copy is selected, which opens it like a click; the tree has a single selection (Peer).
  - Copies that "Respect .gitignore" or "Show Hidden Files" keeps out of the tree are named in a calm banner with the
    option to change.
  - Service: `FileImporting` (CoreKit), `FileManagerFileImporter` (FileSystemKit). The drop area is an AppKit view behind
    the list (`TreeDropView`) (Peer).
  - The copy starts when the drag has ended, not at the drop (Peer). Started at the drop, Kite died in 5 of 22
    hosted step files on macOS 27.0.1 ("memory corruption of free block", in three crash reports always in system
    code); started at the end of the drag, in none of 35. What writes to the freed memory was not found:
    AddressSanitizer and Guard Malloc runs did not crash. Thirty-one file drops onto a terminal, which open no
    editor tab, did not crash either.
- **Alternatives considered:**
  - SwiftUI's `onDrop`: gives no list row, no drag source and no scrolling at the edges.
  - Copying straight to the final name: a half-finished copy would show, and Replace would trash the old item first.
- **Consequences:** No internal move and no progress display for a long copy. Drags that carry file promises instead of
  files (Mail, Photos) are not taken.
