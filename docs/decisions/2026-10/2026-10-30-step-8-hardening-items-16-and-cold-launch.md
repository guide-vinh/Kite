# Step 8 hardening (items 1–6) and cold-launch measurement method
- **Date:** 2026-10-30
- **Author:** Not recorded.

- **Watcher restart:** `WorkspaceViewModel.start()` can run again after its task ends (window closed and reopened);
  git services are reused and only refreshed.
- **Logging:** error descriptions are `.private` — ADR [0021 amendment](../0021-logging-policy.md).
- **File info service** moved to CoreKit (protocol, model, error) and FileSystemKit (implementation) — ADR
  [0022](../0022-file-info-service-in-corekit.md). Folder picking/validating and the SettingsStore
  implementations stay in App.
- **Submodule badge** in the Changes list (existing tokens, EN+VI).
- **Cold-launch method (CLAUDE.md §7, < 1 s):** "usable window" = the main window's SwiftUI content has appeared (its
  `.task` runs; `LaunchTimer.recordFirstWindow()` in `KiteApp`, before the shell environment loads). Measured in the
  app from the kernel's process start time (`sysctl KERN_PROC_PID`, `kp_proc.p_starttime`, includes exec and dyld),
  logged once as `Launch: first window after <ms> ms` plus `os_signpost` event `FirstWindow`. "Cold" = a new process
  per run, not the first launch after a reboot. `make perf-launch` launches the Debug build 3× with
  `KITE_UNDER_TEST=1` (in-memory settings, no project restore), reads the line with `log stream`, prints
  min/median/max, fails at ≥ 1000 ms.
- **Numbers (Lead run):** launch 137 / 140 / 261 ms (min / median / max); `make perf` 50k listing 0.609 / 0.611 /
  0.639 s. Tests: 587 (CoreKit 42, ProcessKit 69, GitKit 79, FileSystemKit 38, TerminalKit 40, App 319).
