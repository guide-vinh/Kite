# 0021 — Logging policy
- **Status:** Accepted
- **Date:** 2026-10-28 (`LoggerFactory` / `LogCategory` in setup `55b072e`; rules applied through 2026-10-29)

## Context
- CLAUDE.md §6: logging uses `os.Logger` with the subsystem from the bundle id and one category per kit. Never log
  file contents, environment variables or secrets. `print` is forbidden outside tests.
- CLAUDE.md §3 forbids singletons, so loggers cannot come from a global; §4 says the logger subsystem comes from
  `Bundle.main` / config.
- Git stderr can contain paths, credentialed remote URLs or hook output (DECISIONS "Step 4").

## Decision
- **CoreKit types:**
  - `LoggerFactory(subsystem:)` creates `Logger`s sharing one subsystem; `logger(for: LogCategory) -> Logger`
    (`Packages/CoreKit/Sources/CoreKit/LoggerFactory.swift:7-16`). Its doc comment: "Never log file contents,
    environment variables or secrets." (line 6).
  - `LogCategory(name:)`: "Each kit declares exactly one category in its own module."
    (`LogCategory.swift:1-2`).
- **One category per module** (each `<Kit>LogCategory.swift:5`): `.processKit` "ProcessKit", `.gitKit` "GitKit",
  `.fileSystemKit` "FileSystemKit", `.terminalKit` "TerminalKit"; the app target has `.app` "App"
  (`App/Settings/AppLogCategory.swift:5`). CoreKit declares no category.
- **Subsystem from the bundle id, built once in the composition root:**
  `bundle.bundleIdentifier ?? ProcessInfo.processInfo.processName` (`App/AppEnvironment.swift:24-25`); loggers are
  injected into services (e.g. `FoundationProcessRunner(logger:)`, `SwiftTermSessionProvider(loggerFactory:)`). The
  `processName` fallback is recorded in review `07a-app-shell.md`.
- **What is not logged, enforced in code comments and reviews:**
  - **git stderr:** "stderr is only inspected here; it is never logged, stored in an error or shown"
    (`GitKit/GitFailureClassifier.swift:4-5`); `GitError.commandFailed` carries no stderr (DECISIONS "Step 3",
    "Step 4"). The git child environment is "never logged" (`GitKit/GitEnvironment.swift:4`).
  - **Environment:** the login-shell fallback logs "the shell path and the reason only — never variable names,
    values or process output" (`ProcessKit/LoginShellEnvironmentProvider.swift:66-70`); the composition root comment
    says the same (`AppEnvironment.swift:77`).
  - **stdin written to a child:** write errors are logged at debug level with the errno only, never content
    (`ProcessKit/StandardInputFeeder.swift:12, 44`; review `04-gitkit-service.md`).
  - **Settings values:** only key names are logged (`SettingsStore.swift:4`, `UserDefaultsSettingsStore.swift:8`).
  - **Terminal content and titles:** not logged; PID and font name are public (review `06-terminalkit.md`
    "Logging"); OSC 52 rejections log only the byte count (`TerminalKit/TerminalDelegateProxy.swift:63`). 7c: "No env
    values / terminal content logged (start errors logged `.private`)" (review `07c-terminal-ui.md`).
  - **Paths** are logged with `privacy: .private` (e.g. `ProjectPickerViewModel.swift:141`,
    `FSEventsFileWatcher.swift:50`; review `05-filesystemkit.md`: "paths `privacy: .private` and no contents").
- **No `print`:** part of the forbidden-pattern grep (`docs/slp/README.md`).

## Alternatives considered
- **A global or `static shared` logger** (not recorded in sources) — excluded by CLAUDE.md §3; loggers are injected.
- **Carry a sanitized stderr summary in `GitError`** — left open in step 3, decided against in step 4: "Add specific
  error cases when a real need appears" (DECISIONS "Step 4").

## Consequences
### Positive
- Every log line is attributable to one kit (one category per module).
- Secrets in env, git stderr and terminal output do not reach the unified log.
### Negative
- Failures caused by git stderr content are reported without details (`commandFailed(exitCode:)` only).
- Some messages mark error descriptions `.public` (e.g. `FileManagerDirectoryLister.swift:39, 76`,
  `PipeDrain.swift:13`); these are system error descriptions, not file contents. Not reviewed beyond that in the
  sources.
### Follow-ups
- None recorded.

## Evidence
- `grep -rn "static let .* = LogCategory" Packages/*/Sources` → exactly the four kit categories above.
- `grep -rn -i "never log\|never logged\|values themselves" App Packages/*/Sources` → `LoggerFactory.swift:6`,
  `SettingsStore.swift:4`, `GitFailureClassifier.swift:5`, `GitEnvironment.swift:4`.
- Review `04-gitkit-service.md`: "stderr is only inspected, for the `not a git repository` marker after exit 128. It
  is never logged or stored."; "A write error is logged at debug level with the errno only, never content."
- Brief `02-processkit.md` self-check: "Logger category, no env values logged".

## References
- [DECISIONS — Step 3 GitKit parser accepted](../DECISIONS.md#2026-10-29--step-3-gitkit-parser-accepted)
- [DECISIONS — Step 4 GitKit service accepted](../DECISIONS.md#2026-10-29--step-4-gitkit-service-accepted)
- Reviews [`04-gitkit-service.md`](../slp/reviews/04-gitkit-service.md),
  [`05-filesystemkit.md`](../slp/reviews/05-filesystemkit.md), [`06-terminalkit.md`](../slp/reviews/06-terminalkit.md),
  [`07a-app-shell.md`](../slp/reviews/07a-app-shell.md), [`07c-terminal-ui.md`](../slp/reviews/07c-terminal-ui.md);
  brief [`02-processkit.md`](../slp/briefs/02-processkit.md)
- Commits: `55b072e` (setup: `LoggerFactory`, `LogCategory`)
- Related: [0010](0010-git-cli-integration.md), [0007](0007-login-shell-environment.md)

## Amendment — 2026-10-30 (step 8, NFR-SEC-08)
- **New rule: error descriptions are `.private`.** `String(describing: error)`, `error.localizedDescription` and any
  value derived from an error (e.g. a `ShellEnvironmentFallbackReason` carrying a `ProcessError`) are logged with
  `privacy: .private`, because Cocoa and process errors can contain paths and file names.
- Changed: `FileManagerDirectoryLister.swift:39, 76`, `FSEventsFileWatcher.swift:60`, `PipeDrain.swift:13`,
  `LoginShellEnvironmentProvider.swift:106`. This supersedes the "Negative" note above that some error descriptions
  are `.public`.
- **May stay `.public`:** counts, byte counts, durations, PIDs, exit statuses, errno numbers, git subcommand names,
  an executable's `lastPathComponent`, settings key names and font names.
- Check: `grep -rn "privacy: .public" App Packages/*/Sources` — every hit is one of the kinds above (list in report
  `docs/slp/reports/08-hardening.md`, item 2).
