# Find-bar tests hold one lock across every Kite test process: the find pasteboard is machine-wide
- **Date:** 2026-12-03
- **Author:** Peer HYGIENE (PO full authority 2026-11-24, decided by the Peer per its brief); recorded by the Peer

- **Context:** `DiffFindBarTests.newTextIsSearchedAgainWhileTheBarHasTheKeyboard` failed in a gate (match count never
  10). The system find bar searches again for the find pasteboard's string, and that pasteboard is one per machine. The
  in-process `.findPasteboard` trait (brief 43) kept this process's suites apart, not a second test process (the other
  heavy slot runs another worktree's tests). Measured: with another process writing the find pasteboard, the test (and
  `newTextIsSearchedAgainInBothColumns`) fails on every run (3/3); alone it passes 10/10.
- **Decision:** `FindPasteboardMachineLock` (an `flock` on `kite-tests-find-pasteboard.lock` in the user's temporary
  folder from `confstr(_CS_DARWIN_USER_TEMP_DIR)`, released by the system if the holder dies) is taken by
  `FindPasteboardTrait` (EditorKit tests) and by `DiffHostedWindow.keepingFindPasteboard` (app tests; a twin file in
  AppTests/Support). A holder over 180 s fails the waiting test instead of hanging it. Measured after: alone 10/10;
  with another process writing the pasteboard while holding the same lock, 10/10 in the second set of 10 (the first
  set had one `newTextIsSearchedAgainInBothColumns` failure on its first run, not explained).
- **Alternatives considered:** Retrying the search or loosening the expected count: rejected (hides a real failure).
  Writing the string back before each new search: narrows the window, does not close it.
- **Consequences:** Find tests of two concurrent runs now take turns. A person typing into any app's find field during
  `make test` can still change the string; that is outside what a test can guard.
