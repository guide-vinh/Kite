# Step 7c terminal UI accepted (Phase 1 MVP features complete)
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **Environment match** (real `LoginShellEnvironmentProvider` + SwiftTerm session vs `$SHELL -l -i -c`): node, claude,
  `git --version` and pwd are identical; the source is `loginShell`.
- **Closing the window keeps terminal sessions alive** until another project opens or the app quits; they reattach
  when the window reopens. Accepted.
- **⌘W closes the tab only while the terminal has focus;** otherwise it closes the window. Exactly one ⌘W item exists
  in the menu. Its disabled state may not refresh live with no window, but the click re-checks. Accepted; the user
  checks it live.
- **Step 8 items:**
  - consolidate the AppTests wait helpers (`waitUntil` / `Poll.until`);
  - investigate one unreproduced test-host hang after a failing test;
  - review link clicks in the terminal.
- **Supervisor verification on main after the merge:** clean rebuild, 377 tests pass (App 137, CoreKit 34,
  ProcessKit 55, GitKit 79, FileSystemKit 35, TerminalKit 37); lint clean; grep clean apart from the justified
  `UserDefaults.standard`.
- ADR: [0007](../0007-login-shell-environment.md), [0018](../0018-terminal-session-lifecycle.md), [0020](../0020-terminal-environment.md)
