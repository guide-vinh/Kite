# Step 32 merged: find bar teardown deadlock
- **Date:** 2026-11-07
- **Author:** Not recorded.

- **Decision:** `EditorController.detach()` closes an open find bar before `removeLayoutManager`; hosted test windows open
  with `animationBehavior = .none`.
- **Reason:** the user had to force quit Kite. In a test host the main thread waited forever in `detach()` →
  `NSTextFinderAsyncSearch stopSearchingAndWait`. Cause found: windows opened while the display is off leave a dispatch
  worker blocked in `NSAnimation`; with the pool starved, the finder's search never starts. Repro test with a 4 s watchdog
  fails 3 of 3 without the fix, passes 3 of 3 with it. Report `docs/slp/reports/32-find-deadlock.md`.
- **Not proven:** that the user's real-app hang had this cause; no `.hang` report from the real app exists.
- **Open:** diff text arriving while the diff's find bar is open still waits about 3 s under a starved pool; fixing it would
  close the bar on every git refresh. Closing an editor tab now also closes its find bar.
- **Supervisor clean gate on main `7e9e207`:** exit 0. App 2074, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 216,
  FileSystemKit 160, CoreKit 93, ProcessKit 74. 0 restarts.
