# Restore a project window's macOS full screen across relaunch
- **Date:** 2026-12-05
- **Author:** Supervisor (MAXRESTORE follow-up: the PO said "full screen"); recorded by Peer maxrestore

- **Context:** project windows set `isRestorable = false` (Kite restores its windows itself from
  `AppSettings.projectWindows`), so AppKit never brings a window back in full screen, and Kite's record had no flag.
  An update relaunch, a quit or a crash brought a full-screen window back as a normal window.
- **Decision:** `ProjectWindowRecord.isFullScreen` (stored only when `true`; older records read as `false`). The
  window's observer view reports `didEnterFullScreen` / `didExitFullScreen` (`onFullScreenChange`) and
  `ProjectWindowsModel.setFullScreen(_:in:)` persists it, except while the app quits, so a window that leaves full
  screen as it closes keeps the flag. A restored window whose record says full screen enters it again once it shows its
  project and is on screen (`FullScreenRestorer`: polls `isVisible`, `Timing.fullScreenRestoreRetry` ×
  `Limits.fullScreenRestoreAttempts`, then `toggleFullScreen`), so AppKit uses the screen the window was placed on and
  `FullScreenFrameKeeper` remembers the frame to come back to as for a user's full screen. Live check `TT.fsrestore`
  (Supervisor: idle-window list and hosted runner, since entering full screen activates the copy) covers both orders
  on a secondary screen, or the hosted runner's only one; `TT.maxrestore` stays in background mode without full screen.
- **Alternatives considered:** turning AppKit window restoration back on: rejected, a system-restored window has no
  project URL and becomes a duplicate (the reason restoration is off). Entering full screen in `viewDidMoveToWindow`:
  rejected, the window is not ordered in yet and AppKit could pick another screen.
- **Consequences:** a window that was in full screen when a run crashed comes back in full screen. The flag is not
  per screen: AppKit enters full screen on whatever screen the restored frame lands on.
