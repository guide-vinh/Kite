# Step 7b file tree + git panel accepted
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **Sidebar:** segmented "Files" / "Changes" tabs; Changes shows the count.
- **Git `unavailable` state:** shown when the first status fails with an error other than "not a repository"; the
  error also goes to the banner.
- **A loaded folder that disappears is dropped from the tree and logged,** with no banner.
- **`ShellEnvironmentLoader` (7b's version) is canonical.**
- **Latency (real FSEvents + git in a temp repo, AppTests integration test):**
  - Lead, 3 runs, medians: create 297 ms, rename 301 ms, delete 316 ms; max 324 ms.
  - Supervisor re-run: 268 / 308 / 285 ms.
  - All under the ~1 s budget. App-level visual timing is pending with the user.
- **Step 8 clean-ups:**
  - remove the unused `workspace.sidebar.*` keys and `SymbolName.sidebar`;
  - format the Changes count with locale-aware formatting.
- ADR: [0007](../0007-login-shell-environment.md), [0011](../0011-filesystemkit-listing-and-watcher.md)
