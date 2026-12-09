# Folder paths printed in the terminal open in Finder on a plain click
- **Date:** 2026-12-09
- **Author:** Supervisor (PO full authority 2026-11-24), brief FOLDERLINK; recorded by the Peer.

- **Context:** PO, 2026-12-09: a folder path such as `/Users/…/file-mau` printed in the terminal should open Finder on a
  click. FR-TERM-26 and FR-TERM-55 did nothing for a folder, also with ⌘. Image paths already open on a plain click (ADR
  2026-12-01 "image paths open on a plain click"). The brief settles: never launch anything (a package is only
  selected), resolve links first, mount nothing, leave relative paths out, a setting beside the image one (on), reuse the
  image click and its detector, Finder behind a protocol.
- **Decision:** `TerminalImagePathDetector.folderPath(at:in:)` reads the text under the cell with the image detector's
  rules for runs, quotes, verbs and spaces, starting only at `/` or `~/`; it is not part of `TerminalLinkHit.link`, so
  nothing that was a link before changes. A second `TerminalImagePathVerifier` checks the readings off the main actor
  with `TerminalFolderPathResolver` (symlinks resolved, `TerminalAutomountGuard` on hover and click alike). A found folder
  is underlined without ⌘ and takes a plain press as an image does (`TerminalGridView+ImageClick`, setting
  `terminal.opensFolderPathsOnClick`, `TerminalInputBehavior.opensFolderPathsOnClick`); ⌘-press uses the same found
  target first, so an unfound `/help` still goes where it went. When that check had not finished (⌘ held for
  the press only), the press still goes where it went, and the folder is looked up and opened on the release (FOLDERLINK3,
  hosted run 48228122580 f3). On the release the folder is looked up again and handed to
  `TerminalLinkHandling.openFolder`, which asks `NSWorkspace.selectFile(nil, inFileViewerRootedAtPath:)` (selecting it in
  its parent if that fails); a package goes to `revealInFinder`. A plain click waits `NSEvent.doubleClickInterval`
  (`TerminalGridView+FolderClick`) and the next press cancels it: Finder comes to the front on the open, and the second
  click of a double click would otherwise land in the new Finder window, where a double click opens files. While the
  program reports the mouse, a drag that starts on a found image or folder path is handed to the program (the held press,
  then the motion) and a double click on a found folder is reported whole (the held click is sent before the second).
- **Alternatives considered:** `NSWorkspace.open(folderURL)`: rejected, it hands the folder to whatever app opens
  folders and would launch a package put in its place between the check and the click. Opening at once like an image:
  rejected, see the double click above; the cost is the double-click time (0.5 s by default) before Finder shows. A
  second detector: rejected by the brief. Relative folder paths: rejected by the brief. Keeping the image rule that a drag
  under mouse reporting is eaten: rejected, the brief asks that a drag still selects, which in Claude Code is the
  program's own selection.
- **Consequences:** A click on a folder within milliseconds of the pointer arriving, or in a window that was not key,
  acts as before (no check ran yet). Paths split by hard line breaks (a program wrapping on its own) are not found, nor
  `key=/path`, `PATH`-style lists, or more than four spaces. Spec FR-TERM-107; FR-TERM-26, 55 and 100 point to it.
