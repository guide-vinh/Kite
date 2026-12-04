# The Chat composer sends pasted and dropped images to Claude Code as file paths
- **Date:** 2026-12-04
- **Author:** Supervisor design choice (brief CHATIMAGE, "the simplest reliable path"); recorded by Peer CHATIMAGE

- **Context:** The Chat composer (ADR 2026-12-04 chat-composer-types-into-the-session) types text into the tab's
  Claude Code session as a bracketed paste; images were out of scope. Claude Code takes an image three ways (its docs,
  "Work with images"): ⌃V reads the system pasteboard, a drag and drop types the file's path, and an image path in the
  prompt. The terminal's ⌘V of an image sends ⌃V (`TerminalTransferController`), which needs the image on the general
  pasteboard; from the composer that would mean writing the user's pasteboard. CLAUDE.md §6: no network, no logging of
  file contents.
- **Decision:**
  - ⌘V and a drop on the composer (`ChatComposerNSTextView`) offer their pasteboard to `ChatImagePasteboardReader`
    first: image files by their own path (no copy), then text wins as before, then image data. The images wait as
    thumbnails above the field (`ChatComposerAttachmentsView`, a remove (x) button each, VoiceOver label "Image
    <name>" / "Pasted image <n>", EN and VI) and go with the next message; images alone may be sent.
  - On send, pasted data is written to a temp file (`FileManagerChatImageStore`, behind `ChatImageStoring`) and the
    paths follow the message after a blank line in the same bracketed paste, each one shell word escaped as the
    terminal types a dropped file (`ChatComposerPayload`, `TerminalShellEscaping`, now public). A failed send brings
    back the draft and the images.
  - **Temp files:** `<user temp folder>/<bundle id>/ChatImages/<UUID>.<ext>`, folder mode 0700. Lifetime: kept
    `Timing.chatImageRetention` (24 h) after writing, so Claude Code can read them during and after the turn; older
    ones are deleted at the next launch (off the main actor) and at each later save. Nothing else deletes them early.
  - **Size limit:** `Limits.chatImageMaxBytes` = 10 MiB per image (pasted data after conversion, or the dropped
    file's size); a larger one is not added and the composer says so.
  - **Types:** PNG, JPEG, GIF, WebP (`ChatImageFormat`, what the Claude API reads). Pasted TIFF or HEIC data is turned
    into PNG; a dropped file of another image type is refused with a message (it is never copied or converted); other
    files are left to the text view.
  - Kite sends nothing over the network and never logs image bytes or paths (a cleanup failure logs its error
    privately).
  - Live proof: the Debug-only command channel gained `pasteImage` (`LiveCheckHook`), which pastes a PNG from a
    private pasteboard of the copy's own (`NSPasteboard.withUniqueName`, released after); LF.chatsend pastes, sends
    and asserts the stub read the message and the temp file's path, and that the file exists.
- **Alternatives considered:** (a) ⌃V like the terminal: needs the image on the general pasteboard at send time, which
  would overwrite or depend on the user's pasteboard, rejected; (b) copying dropped files to the temp folder: no gain,
  Claude Code reads the original path, rejected; (c) deleting the temp files when the Chat closes or the app quits:
  Claude Code may open the file again later in the turn, and a crash would leave them anyway, so a retention sweep was
  chosen; (d) converting every unsupported dropped type: needs a copy, rejected for the simple path.
- **Consequences:** Whether Claude Code shows a pasted path as an `[Image #n]` chip or reads it with its Read tool is
  Claude Code's choice; either way the image reaches the model. The path text stays in the prompt as the user sees it
  in the transcript. A dropped file moved or deleted before Claude Code reads it is not found by Claude Code.
