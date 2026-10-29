# 0007 — Login-shell environment captured once at startup
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §4: read the user's login shell (`$SHELL`, fallback to the account shell via `getpwuid`); capture the
  login-shell environment once at startup (`$SHELL -l -i -c env` style, with a timeout) so PATH includes nvm/brew;
  terminal sessions and git calls use it. No hardcoded paths.
- §6: never log environment variables. §3: never block the main thread.
- rc files print noise, may read stdin, and can be slow (nvm, conda).

## Decision
- **Shell:** `LoginShellResolver` uses `environment["SHELL"]`, else the account shell from `getpwuid_r`. A candidate
  must be non-empty, an absolute path, executable and not a directory; a relative `$SHELL` is rejected.
- **No hardcoded fallback shell:** `ShellEnvironment.shell` is `URL?`, `nil` when no usable shell exists (no
  `/bin/sh`, §4). The terminal shows a readable error for `nil`.
- **Capture:** `LoginShellEnvironmentProvider` runs `<shell> -l -i -c "printf '%s' '<marker>'; env -0"` through the
  injected `ProcessRunner`, with `baseEnvironment` and stdin = null device.
  - `EnvironmentOutputParser` uses only the bytes after the first marker, accepts only NUL-terminated entries,
    splits at the first `=`, skips malformed entries.
  - Marker: `LoginShellEnvironmentProvider.environmentMarker` (public, so tests can build fake output).
- **Fallback:** any failure returns `ShellEnvironment(shell:variables: baseEnvironment, source: .fallback(reason))`
  (`ShellEnvironmentSource`, `ShellEnvironmentFallbackReason`) and logs one warning with the shell path (private)
  and the reason, never names, values or output.
- **Timeouts** (`ProcessKitTiming`): `loginShellEnvironmentTimeout` 10 s, `terminationGracePeriod` 2 s
  (SIGTERM → SIGKILL).
- **Resolved once:** the provider has no cache. The composition root (`App/AppEnvironment.swift`) builds one
  `ShellEnvironmentLoader` with the real `LoginShellEnvironmentProvider` and calls `load()` at startup.
  - `ShellEnvironmentLoader` (`App/Services/ShellEnvironmentLoader.swift`, 7b's version is canonical):
    `@MainActor @Observable`, `State` = `.loading | .ready(ShellEnvironment)`, `load()` strictly idempotent.
  - Git (`WorkspaceViewModel`) and the terminal (`TerminalTabsViewModel`) read the same `.ready` environment.
- The terminal adds `TERM=xterm-256color` and `COLORTERM=truecolor` (STATE design choices).

## Alternatives considered
- **Hardcoded `/bin/sh` fallback** — rejected: §4 forbids hardcoded paths; callers must show an error instead.
- **Caching inside the provider** — rejected: keeps the provider stateless and trivially `Sendable`; resolving once
  is the composition root's job (brief 02).
- **Merging with the app's own environment** — rejected: the runner passes `environment` to the child exactly;
  callers own it (brief 02).
- **Plain `env` output** (newline-separated, no marker) — (not recorded in sources). Brief 02's parser rules
  require values containing `\n` and rc noise before the output to be handled, which `env -0` + marker does.

## Consequences
### Positive
- Terminal and git see the same PATH as the user's login shell (nvm, brew).
- A broken rc file or missing shell degrades to the process environment with a logged reason; the app still starts.
### Negative
- Startup pays for one login shell (manual smoke check: 0.8 s); bounded by the 10 s timeout.
- Processes are signalled by PID, not process group; a grandchild can outlive a timeout.
- When the child exits exactly at the deadline, the result may be reported as a timeout.
- Env capture against the real shell is not a unit test (it depends on the machine, §8); it is covered by the
  hosted-app env-match test.
### Follow-ups
- None recorded beyond the step-8 items in `STATE.md`.

## Evidence
- Review 02: `ProcessKit` 48 tests pass; fake-runner tests cover success, timeout, non-zero exit, signal, missing
  marker, unparsable output and no usable shell (runner not called); parser has 14 fixture tests.
- Report 02: manual `$SHELL -l -i -c "printf '%s' '__M__'; env -0" < /dev/null` → marker + env in 0.8 s.
- Step 7c env match (`AppTests/TerminalEnvironmentMatchTests`, real `LoginShellEnvironmentProvider` + real SwiftTerm
  session vs `$SHELL -l -i -c` outside the app): source `loginShell`; node, claude, `git --version`
  (`git version 2.56.0`) and pwd identical.
- Commit `5202d54` (step 2, 58 tests: CoreKit 10 + ProcessKit 48).
- Since step 4, `FoundationProcessRunner` uses `feeder?.pipe ?? FileHandle.nullDevice`; the env capture passes no
  standard input, so it still gets the null device (ADR 0009).

## References
- [`../DECISIONS.md#2026-10-29--step-2-processkit-accepted-supervisor-decisions-on-the-leads-open-points`](../DECISIONS.md#2026-10-29--step-2-processkit-accepted-supervisor-decisions-on-the-leads-open-points)
  — "Step 2 ProcessKit accepted"
- [`../DECISIONS.md#2026-10-29--step-7c-terminal-ui-accepted-phase-1-mvp-features-complete`](../DECISIONS.md#2026-10-29--step-7c-terminal-ui-accepted-phase-1-mvp-features-complete)
  — "Step 7c terminal UI accepted" (environment match)
- [`../DECISIONS.md#2026-10-29--step-7b-file-tree--git-panel-accepted`](../DECISIONS.md#2026-10-29--step-7b-file-tree--git-panel-accepted)
  — "Step 7b" (`ShellEnvironmentLoader` canonical)
- [Brief](../slp/briefs/02-processkit.md), [report](../slp/reports/02-processkit.md),
  [review](../slp/reviews/02-processkit.md) `02-processkit`; [review 07c](../slp/reviews/07c-terminal-ui.md),
  [report 07c](../slp/reports/07c-terminal-ui.md); [STATE.md](../slp/STATE.md) "Design choices already made",
  "Requirements carried to later steps"
- [ProcessKitTiming.swift](../../Packages/ProcessKit/Sources/ProcessKit/ProcessKitTiming.swift),
  [LoginShellEnvironmentProvider.swift](../../Packages/ProcessKit/Sources/ProcessKit/LoginShellEnvironmentProvider.swift),
  [ShellEnvironmentLoader.swift](../../App/Services/ShellEnvironmentLoader.swift),
  [AppEnvironment.swift](../../App/AppEnvironment.swift)
- Commits `5202d54`, `fec4933`, `3471b3a`

## Amendment 2026-10-29 — clean base environment
### Bug
Kite launched from a Claude Code session: `claude` inside Kite's terminal printed
`Transcript saving is off — inherited CLAUDE_CODE_CHILD_SESSION marker`. The capture ran with Kite's whole inherited
process environment (`baseEnvironment: processEnvironment` in the composition root), so `CLAUDE_CODE_*`, a parent's
`VIRTUAL_ENV`, `TERM_PROGRAM`, ... leaked into every terminal and git call; the fallback returned the same environment.

### Decision
- The login shell starts from a clean, launchd-like base environment (like Terminal.app); the shell's startup files
  (`path_helper`, profile/rc files) build the rest. The result depends only on the account and the startup files,
  not on how Kite was launched.
- Allowlist (`LoginShellBaseEnvironmentKey.all`, one comment per entry), built by `LoginShellBaseEnvironment.make`
  from injectable `LoginShellSystemValues` (`live()` in the app):
  - `HOME`, `USER` — account record `getpwuid_r(getuid())` (`pw_dir`, `pw_name`); `LOGNAME` = `USER`;
  - `SHELL` — path of the resolved shell actually executed;
  - `TMPDIR` — `confstr(_CS_DARWIN_USER_TEMP_DIR)`, else `FileManager.default.temporaryDirectory`;
  - `LANG` — `ll_RR.UTF-8` from `Locale.current` (only a two-letter ASCII country region, else omitted);
    `POSIXLocaleName` duplicates TerminalKit's rule because kits must not depend on each other;
  - `PATH` — `confstr(_CS_PATH)` (system default search path);
  - `__CF_USER_TEXT_ENCODING` — the only key copied from the inherited environment, if present.
  A key whose value cannot be derived (or is empty) is omitted; no literal fallback values.
- **Fallback change:** every failure reason returns
  `ShellEnvironment(shell:, variables: <same clean base>, source: .fallback(reason))`; for `noUsableShell` the base
  has no `SHELL`. The warning reads "Using clean base environment" and still logs only the shell path (private) and
  the reason.
- API: the designated init is `init(runner:shellResolver:inheritedEnvironment:systemValues:logger:timeout:)`. The old
  `init(runner:shellResolver:baseEnvironment:logger:timeout:)` stays (composition root unchanged) and forwards with
  `.live()`; its dictionary now means the **inherited** environment.
- `getpwuid_r` buffer handling moved to `PasswordEntryReader`, shared with `LoginShellResolver.accountShellPath`
  (public API and behaviour unchanged).

### Consequences
- Terminals and git calls no longer see variables of whatever process launched Kite.
- The fallback `PATH` is now the system default only (no brew/nvm entries); the previous fallback could include
  them only by accident of the launching process.

### Evidence
- `ProcessKitTests`: `LoginShellEnvironmentProviderTests.captureRunsWithExactlyTheCleanBaseEnvironment` (exact
  8-key dictionary, keys ⊆ allowlist), the fallback tests for every reason (`expectCleanFallback`),
  `legacyInitTreatsBaseEnvironmentAsInherited`; `LoginShellBaseEnvironmentTests` (7 tests: omission of missing or
  empty values, no `LANG` without a country region, `LOGNAME == USER`, `__CF_USER_TEXT_ENCODING` only when
  inherited); `LoginShellSystemValuesLiveTests` (4 tests); `LoginShellEnvironmentRealShellTests` (real shell,
  inherited `CLAUDE_CODE_CHILD_SESSION` and a unique `KITE_LEAK_*` key are absent, source `loginShell`).
- ProcessKit: 69 tests in 12 suites pass. Report: [fix-clean-shell-env](../slp/reports/fix-clean-shell-env.md).
