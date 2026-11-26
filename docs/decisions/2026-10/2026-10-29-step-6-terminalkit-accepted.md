# Step 6 TerminalKit accepted
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **`TerminalSession.view` is `AnyObject`** (documented as the `NSView`), so CoreKit stays free of AppKit. Step 7c
  casts it with `as? NSView` and shows an error if the cast fails.
- **OSC 52:** SwiftTerm v1.19.0 lets programs write *and read* the clipboard without any user action. A delegate
  proxy now handles it (Supervisor read the code):
  - reads always return `nil`;
  - writes are denied by default (`ClipboardWritePolicy.deny`).
  - Programs that copy through OSC 52 will therefore not reach the clipboard. A Settings opt-in may come later.
- **Title reports (CSI 20t/21t)** get SwiftTerm's fixed empty reply and never echo the title (tested), which covers
  CVE-2022-23465. Accepted.
- **Accepted for Phase 1:**
  - SIGKILL is sent to the shell PID only, not its process group;
  - link clicks open only on a user click; review them in step 8.
- **Sessions released without `terminate()`** are killed and reaped off the main thread. 7c must still call
  `terminate()` when a tab closes, so the exit is reported.
- ADR: [0012](../0012-terminal-session-view-anyobject.md), [0013](../0013-terminal-escape-sequence-security.md), [0018](../0018-terminal-session-lifecycle.md)
