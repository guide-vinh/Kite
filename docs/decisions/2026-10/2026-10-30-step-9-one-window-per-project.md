# Step 9: one window per project (multi-window, like Xcode)
- **Date:** 2026-10-30
- **Author:** Not recorded.

- **Decision (user, 2026-10-30):** each project opens in its own independent window; this supersedes "opening another
  project replaces the workspace" — ADR [0023](../0023-multi-window-per-project.md); ADR
  [0018](../0018-terminal-session-lifecycle.md) amended (sessions end when their window closes; ⌘T free because
  window tabbing is disallowed).
- **Design choices (Lead):** restore via our own `projects.open` list (the macOS default "close windows when quitting"
  disables SwiftUI restoration), `projects.lastOpened` migrated once then cleared; Welcome at launch with nothing to
  restore and after the last project window closes; pane sizes app-wide in storage but per-window state; teardown on
  `NSWindow.willCloseNotification`; a project window whose folder is gone reports to the Welcome banner and closes.
- **Lead verification:** clean gate exit 0; 617 tests (CoreKit 42, ProcessKit 69, GitKit 79, FileSystemKit 38,
  TerminalKit 40, App 349); only allowlisted warnings; cold launch 170 / 181 / 269 ms. Live two-window check by the
  Peer on a renamed-bundle copy (real defaults untouched). Review: `docs/slp/reviews/09-multi-window.md`.
