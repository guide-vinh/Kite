# G11: an image path printed in the terminal opens in an image viewer pane over the terminal, inside the project or not (G11 Peer, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** G11 Peer, PO full authority 2026-11-24

- *Context:* PO: when Claude Code makes images to review and prints their paths, Kite cannot show them; the user opens
  Finder. Measured before the change (report G11, step 1): on both engines a bare image path outside the project was
  detected but ⌘-click did nothing (the step 50 rule opens bare paths only inside the project), `~/` paths never
  resolved, paths with spaces were not detected, and a project-relative image opened as an editor tab, visible only
  while the editor area is shown (not with Maximize Terminal). The ADE ADR keeps code viewing as review support.
- *Decision:*
  - **Detection** (`TerminalImagePathDetector`, pure): an image extension the viewer decodes, ending a path; quoted
    text with spaces, or an unquoted run joined back over at most 4 spaced words to one starting with `/` or `~/`;
    soft wraps, backticks, quotes, trailing `:` `)` `.` handled. A joined guess counts only if the file exists.
  - **Opening:** ⌘-click (the existing link gesture) or the context menu's Open Image / Quick Look, on both engines.
    The file is resolved off the main actor (`~/` under home, relative against the shell's folder, then the project
    root) and shown inside or outside the project: an image is only shown, never launched. The ⌘-hover underline waits
    for the file, as for bare paths. A missing file opens the viewer with a message; nothing opens by itself.
  - **Placement:** a pane over the trailing half of the terminal panel's tab area (whole panel below 2 × 240 pt), not
    an editor tab and not a split that resizes the terminal. It works with the editor area hidden or the terminal
    maximized. It takes the keyboard on open (the user asked for it); ←/→ step through the images the tab printed,
    in print order (each once, at its last printing); Esc or Close gives the keyboard back to the terminal.
  - **Reload:** the shown file's fingerprint is read every 0.5 s while the viewer is open (one `stat` off the main
    actor); a change decodes it again, so an agent re-rendering the same path is seen at once.
  - Open Last Image in Terminal Output, ⌥⌘I in both presets (`.terminal` context): the newest image the focused tab
    printed, from its scrollback text (last 20 000 lines, 4 MiB).
- *Alternatives considered:*
  - The editor area (an image tab, as project-relative images opened before). Rejected: hidden in the terminal-first
    layout (Maximize Terminal restores the layout first, which moves the user's panes), adds a tab per render to the
    tab strip and the remembered tabs, and stepping between images does not fit tabs. Rendered for comparison
    (`g11-editor-*`).
  - A side-by-side split beside the terminal. Rejected: opening and closing an image would resize the PTY, so Claude
    Code redraws its whole screen twice per image.
  - FSEvents on the image's folder for reload. Rejected: the folder may be the home folder or `/tmp`, watched
    recursively; one `stat` per half second of one file is cheaper and also sees a file that appears later.
  - A separate floating window. Rejected: another window to manage and to lose behind the project window.
- *Consequences:*
  - The pane covers the right half of the terminal text while open; the terminal is never resized.
  - Reload resets the zoom to Fit (a new decode).
  - An open `NSMenu` cannot be rendered offscreen; the context menu's items are asserted by tests, not rendered.
  - Spec FR-TERM-100 (Partially until a live check on a real agent session), FR-TERM-101, FR-TERM-102.
