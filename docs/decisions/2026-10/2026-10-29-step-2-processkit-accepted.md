# Step 2 ProcessKit accepted (Supervisor decisions on the Lead's open points)
- **Date:** 2026-10-29
- **Author:** Supervisor decisions on the Lead's open points

- **`ShellEnvironment.shell` is `URL?`, with `nil` when no usable shell exists.** There is no hardcoded `/bin/sh`
  fallback (§4); the terminal step must show a readable error for `nil`.
- **The login-shell environment is resolved once at app startup by the composition root and injected.**
  `LoginShellEnvironmentProvider` has no cache. This is a requirement for the integration steps (7b/7c).
- **Accepted for Phase 1 (known limitations):**
  - Processes are signalled by PID, not process group, so a grandchild can outlive a timeout.
  - Env capture against the real login shell is not automated; it is verified in the running app (step 7c).
  - When the child exits exactly at the deadline, the result may be reported as a timeout.
- **Accepted deviations:**
  - a public `environmentMarker`;
  - a relative `$SHELL` is rejected;
  - the login-shell timeout is 10 s and the SIGTERM-to-SIGKILL grace period is 2 s (named constants in
    `ProcessKitTiming`).
- ADR: [0007](../0007-login-shell-environment.md), [0020](../0020-terminal-environment.md)
