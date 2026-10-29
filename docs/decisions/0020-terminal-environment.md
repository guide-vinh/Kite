# 0020 — Terminal environment
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §4: terminal sessions use the login-shell environment resolved at startup, so `PATH` includes
  nvm/brew/etc.; no hardcoded paths or shells.
- The environment is captured once by the composition root ([0007](0007-login-shell-environment.md));
  `ShellEnvironment.shell` is `URL?` and `nil` when no usable shell exists, with no `/bin/sh` fallback
  (DECISIONS "Step 2").
- Step 6 (TerminalKit) had to decide what the terminal adds on top of the captured variables and how the shell is
  started as a login shell (brief `06-terminalkit.md`).

## Decision
- **Variables, built by the pure `TerminalEnvironmentBuilder`** (`TerminalEnvironmentBuilder.swift:3-26`), in this order:
  1. the captured `ShellEnvironment.variables`, nothing dropped;
  2. `TERM=xterm-256color` and `COLORTERM=truecolor`, overriding captured values
     (`TerminalKitDefaults.swift:4, 6`; keys in `TerminalEnvironmentKey.swift:3-4`);
  3. `LANG` only when missing: derived from the locale as `<language>_<REGION>.UTF-8`, only when the region is an
     ISO 3166-1 alpha-2 code (two ASCII letters) (`posixLocaleName(for:)`, lines 41-48; `isCountryCode`, lines 51-54);
     if the locale gives no such name, `LC_CTYPE=UTF-8` is set only when neither `LANG` nor `LC_CTYPE` exists
     (lines 17-23; `TerminalKitDefaults.fallbackCharacterType`, line 10). No region is ever invented.
  4. `TerminalConfiguration.environmentOverrides` win over everything (line 24). The app passes none: it uses the
     default `[:]` (`TerminalConfiguration.swift:21`; `TerminalConfigurationFactory.swift:17-22`).
- **Locale source:** `SwiftTermSessionProvider` passes `Locale.current` (`SwiftTermSessionProvider.swift:17`);
  `SwiftTermSession.init` takes an injected `locale` so tests pin it (`SwiftTermSession.swift:43, 54-58`). Review
  `06-terminalkit.md` open item 5: a runtime value, not a literal.
- **Entries** are passed to SwiftTerm as sorted `KEY=value` strings (`entries(...)`, lines 29-37).
- **Login shell via argv[0], not `-l`:** `startProcess(executable: shell.path, args: [], environment:,
  execName: "-" + shell.lastPathComponent, currentDirectory: project root)` (`SwiftTermSession.swift:95-101`;
  `TerminalKitDefaults.loginShellArgv0Prefix = "-"`, line 16). For example `/bin/zsh` runs with argv `["-zsh"]`.
- **No usable shell:** `SwiftTermSession.start()` throws `TerminalError.noUsableShell` when
  `configuration.shellEnvironment.shell` is `nil` (`SwiftTermSession.swift:91-92`). The app checks first and shows
  the error in the tab without creating a session (`TerminalTabsViewModel.swift:166-169`). The message is localized
  (`TerminalError.swift:15-19`, table `TerminalErrors`).
- When the captured environment came from the fallback (`source` is `.fallback`), the terminal panel shows a
  dismissible notice (`TerminalTabsViewModel.showsFallbackNotice`, lines 71-76; `TerminalFallbackNoticeView.swift`).

## Alternatives considered
- **`-l` flag instead of argv[0] `-name`** — rejected: "`-l` is not universal (e.g. `tcsh` requires `-l` as the only
  argument, older `sh` lacks it)"; the leading dash is the `login(1)` / Terminal.app convention every POSIX shell
  honours (brief `06-terminalkit.md`, design choice).
- **Always set `LANG`, inventing a region** — rejected; `en_001` ("World") is not a POSIX locale name, so no `LANG`
  is produced (test `nonISORegionIsNotUsedForLang`, report `06-terminalkit.md`).
- **Hardcoded `/bin/sh` when no shell is found** — rejected in step 2 (CLAUDE.md §4; DECISIONS "Step 2").

## Consequences
### Positive
- Programs in the terminal see the same `PATH` as the user's login shell, plus 256-colour and truecolor support.
- A user-set `LANG` is never overwritten.
- No shell is hardcoded; a missing shell gives a readable error.
### Negative
- `LANG` follows the app's `Locale.current`, which may differ from the user's shell locale when the captured
  environment has no `LANG`.
- `TERM` and `COLORTERM` from the captured environment are always replaced.
### Follow-ups
- None recorded.

## Evidence
- Step-6 tests (report `06-terminalkit.md`): `LANG` derived from the locale (`vi_VN` → `vi_VN.UTF-8`); `LANG` kept when
  present; `en_001` gives no `LANG`; overrides win, including over `TERM`; an integration test checks
  `"$TERM" = xterm-256color` and `"$COLORTERM" = truecolor` in a real shell
  (`SwiftTermSessionProcessTests.swift:54-55`).
- 7c environment match: real `LoginShellEnvironmentProvider` + SwiftTerm session vs `$SHELL -l -i -c`: node, claude,
  `git --version` and pwd identical; source `loginShell` (DECISIONS "Step 7c").
- Review `06-terminalkit.md` "Checked and fine": login shell `execName = "-" + shell.lastPathComponent` (named
  constant); captured variables kept; `TERM`/`COLORTERM` override; overrides win.

## References
- [DECISIONS — Step 2 ProcessKit accepted](../DECISIONS.md#2026-10-29--step-2-processkit-accepted-supervisor-decisions-on-the-leads-open-points)
- [DECISIONS — Step 6 TerminalKit accepted](../DECISIONS.md#2026-10-29--step-6-terminalkit-accepted)
- [DECISIONS — Step 7c terminal UI accepted](../DECISIONS.md#2026-10-29--step-7c-terminal-ui-accepted-phase-1-mvp-features-complete)
- Brief [`06-terminalkit.md`](../slp/briefs/06-terminalkit.md), review [`06-terminalkit.md`](../slp/reviews/06-terminalkit.md),
  report [`06-terminalkit.md`](../slp/reports/06-terminalkit.md)
- Commits: merge `0e5da44` (step 6), merge `add2942` (step 7c)
- Related: [0007](0007-login-shell-environment.md), [0018](0018-terminal-session-lifecycle.md)
