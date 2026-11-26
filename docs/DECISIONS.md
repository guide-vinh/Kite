# Decisions

Format: date — decision — reason. Newest last.

## 2026-10-28 — Project structure
- **`App/` is the Xcode app target**, not a Swift package. View models are tested in the `KiteTests`
  target (`xcodebuild test`). Feature code lives in `Packages/{CoreKit,ProcessKit,GitKit,FileSystemKit,TerminalKit}`.
  Reason: user's choice.
- **Bundle id `com.kite.app`.** Reason: user's choice.
- **Each package uses `swift-tools-version: 6.2`, `swiftLanguageModes: [.v6]` and `.treatAllWarnings(as: .error)`**
  (the Swift 6 language mode implies complete strict concurrency). Reason: warnings-as-errors applies to our code only,
  not to the remote SwiftTerm package.
- **`.gitignore` filter toggle is in Phase 1:** a protocol `IgnoreChecking` in CoreKit, implemented in GitKit with
  `git check-ignore -z --stdin`. Reason: CLAUDE.md §7; user confirmed.
- **Tooling: XcodeGen + SwiftFormat via Homebrew; SwiftLint is not used in Phase 1.** Reason: user's choice.
- ADR: [0001](decisions/0001-app-target-and-local-packages.md)

## 2026-10-28 — SwiftTerm v1.19.0 pinned by commit `464df5207fc2432e16c9a23abe538187196daf5f`
- **Why v1.19.0:** it is the latest stable 1.x release (2026-08-18) and it includes the 1.18.0 fix for
  "dropped child-exit event for fast-exiting processes". The newer tags were rejected:
  - v1.20.0 is flagged as a *prerelease* ("one last release before we land the breaking changes").
  - v1.99.x is a 2.0 preview that changes APIs.
- **API we rely on, checked in the v1.19.0 source:**
  - `LocalProcessTerminalView.startProcess(executable:args:environment:execName:currentDirectory:)`
  - `LocalProcessTerminalViewDelegate.processTerminated(source:exitCode:)`
- **Why pin by commit SHA instead of `exact:` version:** a tag can be moved to other code; a commit SHA cannot.
- **Known vulnerabilities:** CVE-2022-23465 / GHSA-jq43-q8mx-r7mq (title-reporting escape → command injection) was
  fixed in 1.2.0, so it does not affect 1.19.0. OSV returns no advisories for 1.19.0. `make audit` re-checks two things:
  1. the tag still points to the pinned SHA;
  2. OSV advisories for the version.

  OSV does not index SwiftTerm *by commit*: a commit query for the vulnerable 1.0.7 returned `{}`. The audit
  therefore queries by package and version, which was verified to flag 1.0.7.
- **Transitive dependencies:**
  - `swift-argument-parser` 1.8.2 (`6a52f32…`) is resolved, because SwiftTerm's own CLI/sample targets declare it. It is
    not linked into Kite.
  - `swift-docc-plugin` is declared but SwiftPM did not resolve it.
  - SwiftTerm runs one build-tool plugin, `SwiftTermBuildInfoPlugin`. It was reviewed at this commit: it only runs
    read-only `git` commands inside the SwiftTerm checkout and writes a Swift file with branch/tag/commit strings.
    No network access, nothing read outside that checkout. Builds therefore pass `-skipPackagePluginValidation`.
  - Approved by the user on 2026-10-28.
- **Lock enforcement:**
  - Xcode 27 does not write a project-level `Package.resolved` for this project. Tried with a metadata directory,
    with a direct project-level declaration and with an empty package cache; none of them produced one. So
    `-onlyUsePackageVersionsFromResolvedFile` would enforce nothing.
  - Instead, `make verify-pins` (run before every `build`/`test`) compares Xcode's checkout (`workspace-state.json`)
    with the committed `Packages/TerminalKit/Package.resolved`. A different revision or an unexpected package fails
    the build; this was verified with a tampered lockfile.
  - Dependency updates only happen through `make resolve`; review the lockfile diff before committing.
- **Prerequisite:** SwiftTerm compiles a Metal shader, so Xcode's *Metal Toolchain* component must be installed:
  `xcodebuild -downloadComponent MetalToolchain` (Apple component, about 840 MB).
- ADR: [0002](decisions/0002-swiftterm-pinned-by-commit.md), [0003](decisions/0003-lock-enforcement-verify-pins.md), [0013](decisions/0013-terminal-escape-sequence-security.md)

## 2026-10-28 — Working model: Supervisor–Lead–Peer
- **The `slp-rules` plugin only injects rules; the roles are run with Claude Code subagents.** The main session is
  Supervisor + Lead: it writes briefs, reviews, re-runs build/test as evidence, accepts and commits.
- **A new Peer subagent implements each step.** Handoff happens only through `docs/slp/`.
- Reason: user's choice, to save tokens; no Peer needs the chat history. See `docs/slp/README.md`.
- ADR: [0004](decisions/0004-slp-working-model.md)

## 2026-10-28 — Known non-diagnostic build output → resolved 2026-10-29
- **Two "warning:" lines do not come from our code and cannot be turned off by a build setting.** Exact text:
  - Xcode's `appintentsmetadataprocessor`: `warning: Metadata extraction skipped, no AppIntents.framework dependency found`
  - SwiftPM, while packaging SwiftTerm's resource bundle: `warning: missing creator for mutated node: ('…/SwiftTerm_SwiftTerm.bundle/Contents/MacOS')`
- **Decision (Supervisor, under the authority delegated on 2026-10-29): approved exceptions, matched exactly** in
  `scripts/allowed-warnings.txt`.
- **The rule is enforced more strictly than before:** `make build` and `make test` now fail on *any* other `warning:`
  line (`scripts/check-warnings.sh`, with `pipefail`). Verified with an injected compiler warning, and with the same
  "missing creator" warning for a different bundle; both were rejected (exit 1).
  **Superseded in part:** the `.SHELLFLAGS` pipefail never worked under GNU Make 3.81. See "Build gates under GNU
  Make 3.81" and ADR [0008](decisions/0008-build-failure-propagation-make-381.md).
- ADR: [0005](decisions/0005-zero-warning-gate.md)

## 2026-10-29 — Authority delegated to the Supervisor
- **The user delegated full decision authority to the Supervisor (main session).** Issues are discussed with the Lead,
  then decided, and work continues without waiting for the user.
- **Roles clarified by the user (2026-10-29):**
  - The Supervisor does not code. It hands each step to a Lead and reviews only the final result.
  - The Lead writes the brief, assigns Peers and reviews them until the work is accepted.
  - Peers implement.

  See `docs/slp/README.md`.
- **Note:** the commit-msg hook and the zero-warning gate (this commit) were written by the Supervisor before this
  clarification. They are build infrastructure, verified with positive and negative tests. From step 2 on, all code
  goes through Lead → Peer.
- ADR: [0004](decisions/0004-slp-working-model.md)

## 2026-10-29 — Commit message hook
- **`scripts/git-hooks/commit-msg` enforces Conventional Commits.** `make hooks` installs it; `make generate` runs that.
  Reason: user request; CLAUDE.md §9.6.
- ADR: [0006](decisions/0006-conventional-commits-hook.md)

## 2026-10-29 — Step 2 ProcessKit accepted (Supervisor decisions on the Lead's open points)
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
- ADR: [0007](decisions/0007-login-shell-environment.md), [0020](decisions/0020-terminal-environment.md)

## 2026-10-29 — Step 3 GitKit parser accepted
- **Invalid UTF-8 in a path fails the whole status with `parseFailed`.** This is the strict option; revisit if real
  repos hit it.
- **`GitStatus.branch` is optional,** so empty input is a valid, empty status.
- **`GitError.commandFailed(exitCode:)` carries no stderr.** Step 4 decides whether a sanitized summary is safe to show.
- ADR: [0010](decisions/0010-git-cli-integration.md)

## 2026-10-29 — Build gates under GNU Make 3.81
- **The `.SHELLFLAGS` pipefail approach never worked** (macOS make 3.81 ignores it), so piped build and test recipes
  masked failures.
- **Fix: `scripts/run-logged.sh`** propagates the command's status. `make test-gates` proves it, and so did a
  Supervisor probe: a failing test gives exit 2.
- **The warning gate must fail closed when the log or allowlist is missing** (fix round requested).
- **Known limitation:** only make 3.81 was tested.
- **Step 4:** `CLIIgnoreChecker` uses `git check-ignore -z -- <paths>` in batches (option B). `ProcessRunner` stdin
  support is deferred until a feature needs it. `GitKitTests` may depend on `ProcessKit` (test target only).
- **Correction (2026-10-29): option B is infeasible.** git 2.56.0 rejects `check-ignore -z` without `--stdin`
  (`fatal: -z only makes sense with --stdin`, exit 128; reproduced by the Supervisor), and output without `-z` is
  C-quoted, which §5 forbids.
  - **Decision: option A.** `ProcessRunner` gains `standardInput: Data?`. An extension keeps the 5-argument
    signature, so existing callers are unchanged.
  - **The change to accepted step-2 code** is limited to the runner, the protocol, one helper and the fake, and is
    re-reviewed in step 4.
  - **Lesson:** the Supervisor decided B without checking git's real behaviour. Verify tool behaviour before choosing.
- ADR: [0008](decisions/0008-build-failure-propagation-make-381.md), [0009](decisions/0009-process-runner-stdin.md), [0005](decisions/0005-zero-warning-gate.md)

## 2026-10-29 — Step 5 FileSystemKit accepted
- **Approved exception: the 50k-entry listing perf test is opt-in** (`KITE_PERF_TESTS=1`).
  - Creating 50k files backs up fseventsd: with the perf test enabled, 2 watcher tests time out at 5 s (Supervisor
    reproduced 2 failures).
  - Run on its own, it passes (`--filter listsFiftyThousandEntries`). Supervisor's run: min 0.584 s, median
    0.588 s, max 0.598 s (Debug), under the 1 s budget.
  - Step 8 adds an isolated `make perf`.
- **Observed risk for step 8 to measure:** bulk file creation (e.g. `npm install`) can delay FSEvents delivery by
  seconds. Measure latency against the ~1 s target in the running app.
- **The 800 ms coalescing cap has no deterministic test** (it would need an injected clock). Accepted for Phase 1.
- **Known limitations, passed to step 7b:**
  - when `.git` is a file (worktree or submodule checkout), no git-metadata events are produced;
  - directory URLs in events end with `/`, so compare standardized file-path URLs;
  - not run on macOS 14.
- **The lister takes a `locale` argument;** tests pin `en_US` (§8, no dependence on machine state).
- ADR: [0011](decisions/0011-filesystemkit-listing-and-watcher.md)

## 2026-10-29 — Step 6 TerminalKit accepted
- **`TerminalSession.view` is `AnyObject`** (documented as the `NSView`), so CoreKit stays free of AppKit. Step 7c
  casts it with `as? NSView` and shows an error if the cast fails.
- **OSC 52:** SwiftTerm v1.19.0 lets programs write *and read* the clipboard without any user action. A delegate
  proxy now handles it (Supervisor read the code):
  - reads always return `nil`;
  - writes are denied by default (`ClipboardWritePolicy.deny`).
  - Programs that copy through OSC 52 will therefore not reach the clipboard. A Settings opt-in may come later.
- **Title reports (CSI 20t/21t)** get SwiftTerm's fixed empty reply and never echo the title (tested), which covers
  CVE-2022-23465. Accepted.
- **Accepted for Phase 1:**
  - SIGKILL is sent to the shell PID only, not its process group;
  - link clicks open only on a user click; review them in step 8.
- **Sessions released without `terminate()`** are killed and reaped off the main thread. 7c must still call
  `terminate()` when a tab closes, so the exit is reported.
- ADR: [0012](decisions/0012-terminal-session-view-anyobject.md), [0013](decisions/0013-terminal-escape-sequence-security.md), [0018](decisions/0018-terminal-session-lifecycle.md)

## 2026-10-29 — Step 4 GitKit service accepted
- **`GitService.status(at:)` returns `GitRepositoryStatus`** (repo root + `GitStatus` + operation in progress:
  merge/rebase). The step-3 model is unchanged.
- **`GitError.commandFailed` never carries stderr.** Stderr is only inspected to detect "not a repository", because
  it can contain paths, credentialed remote URLs or hook output. Add specific error cases when a real need appears.
- **Untracked files are listed with `--untracked-files=all`,** ignoring the user's `status.showUntrackedFiles`, so
  the panel is consistent.
- **The repo-locating variables are stripped from the inherited environment** (`GIT_DIR`, `GIT_WORK_TREE`,
  `GIT_INDEX_FILE`, `GIT_COMMON_DIR`, `GIT_OBJECT_DIRECTORY`, `GIT_NAMESPACE`), so git always inspects the opened
  folder.
- **`CLIIgnoreChecker` uses `git check-ignore -z --stdin`** in batches, through the new
  `ProcessRunner.standardInput`.
  - Supervisor re-checked the step-2 delta: only `ProcessRunner.swift`, `FoundationProcessRunner.swift`,
    `StandardInputFeeder.swift` (new) and `FakeProcessRunner.swift` changed; the 5-argument call is kept; the 48
    original ProcessKit tests pass, plus 7 new.
- **Known limitations:**
  - a repository root path containing a newline gives `parseFailed`;
  - cherry-pick and revert in progress are not detected;
  - a process killed by a signal is reported as `commandFailed(-signal)`.
- ADR: [0009](decisions/0009-process-runner-stdin.md), [0010](decisions/0010-git-cli-integration.md), [0021](decisions/0021-logging-policy.md)

## 2026-10-29 — Step 7b file tree + git panel accepted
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
- ADR: [0007](decisions/0007-login-shell-environment.md), [0011](decisions/0011-filesystemkit-listing-and-watcher.md)

## 2026-10-29 — Step 7c terminal UI accepted (Phase 1 MVP features complete)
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
- ADR: [0007](decisions/0007-login-shell-environment.md), [0018](decisions/0018-terminal-session-lifecycle.md), [0020](decisions/0020-terminal-environment.md)

## 2026-10-29 — Step 7a App shell accepted (recorded retroactively)
- **Design choices accepted by the Supervisor** (review `07a-app-shell.md`):
  - `FolderPicking` and `FolderValidating` stay in `App/`, because they are UI adapters.
  - Missing recent projects are marked, not pruned, and can be removed or cleared.
  - The settings namespace is `AppSettings`.
  - A single `Window` scene; opening a folder replaces the workspace.
  - The last project is restored on launch silently.
  - Layout saves are debounced by `Timing.layoutSaveDebounce`, with a save on quit or disappear.
  - `terminalFontName` defaults to `nil`, meaning the system monospaced font.
- **Hosted tests are isolated from the user's defaults** (§8):
  - the scheme test action sets `KITE_UNDER_TEST=1` (Supervisor-authorised `project.yml` change);
  - under test the last project is not restored and the store is always `InMemorySettingsStore`;
  - `UserDefaultsSettingsStore` tests use `TemporaryDefaultsSuite` (`$TMPDIR/kite-tests-<UUID>/defaults.plist`).
  - Reason: 64 + 1 leaked plists in `~/Library/Preferences`, then a `cfprefsd` race when deleting them.
- **`UserDefaults.standard` is used only in the composition root** (`App/AppEnvironment.swift`, with a comment).
- **7b/7c integration contract** (STATE):
  - `App/Services/ShellEnvironmentLoader.swift` is owned by 7b, with a fixed signature; `AppEnvironment` creates it
    once and calls `load()` at startup.
  - Each step uses its own string table: 7b `Workspace.xcstrings`, 7c `Terminal.xcstrings`.
  - The Lead that finishes second merges main and resolves the conflicts.
- **⌘W clashes with the system Close Window item;** handed to 7c (resolved there).
- **Pending with the user** (the screen was locked): the visual light/dark check, pane sizes after relaunch, the
  real Open Folder… panel flow.
- ADR: [0014](decisions/0014-hosted-app-test-isolation.md), [0017](decisions/0017-typed-settings.md), [0018](decisions/0018-terminal-session-lifecycle.md), [0019](decisions/0019-string-catalogs.md)

## 2026-10-29 — App icon
- **Prompt Kite, with the tail removed,** chosen by the user. The Lead had recommended Glide; the third concept
  was Facet.
- **Source:** `design/kite-logo.pen` (pen.app), frame "Prompt Kite — final"; the 32 and 16 px masters are redrawn
  on the pixel grid.
- **AppIcon set** with 10 mac slots in `App/Resources/Assets.xcassets/AppIcon.appiconset/`; `project.yml` gains
  `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`. Commit `e7932a6`.
- ADR: [0015](decisions/0015-app-icon-prompt-kite.md)

## 2026-10-29 — UI redesign requested
- **The user finds the current UI ugly and asked for a redesign.**
- **Design first, in pen.app, by a Design Lead; no code changes in that task.** Status: Proposed, outcome pending.
- ADR: [0016](decisions/0016-ui-redesign-via-pen.md)

## 2026-10-29 — UI design round 3 chosen for implementation
- **Round 1:** the user found it "okay".
- **Round 2 ("Elevate"):** rejected, because the window title band was too thick and served no purpose.
- **Round 3, option A, approved by the user for implementation (user decision, 2026-10-29: go ahead with it for now):**
  - no title band: content runs to the top, the project name sits in the sidebar's top row, the branch moves to the
    Changes header and the terminal tab strip;
  - from round 2, only the lightweight items are kept (accent color, terminal palettes, indent guides, running dot,
    row pulse).
- **The ui-ux-pro-max skill** (commit `28b3b8d`, audited: stdlib only, no network) was used read-only from the
  scratchpad. Its `stack/.mcp.json` npx servers were not used.
- **Implementation** goes to the UI-impl Lead in the same step. ADR 0016 becomes Accepted when it merges.

## 2026-10-29 — Login-shell capture starts from a clean base environment
- **Bug:** the capture ran with Kite's inherited process environment, so variables of the launching process
  (e.g. `CLAUDE_CODE_CHILD_SESSION`) leaked into every terminal and git call, and the fallback returned them too.
- **Decision:** the login shell starts from an allowlist only (`HOME`, `USER`, `LOGNAME`, `SHELL`, `TMPDIR`, `LANG`,
  `PATH` = `confstr(_CS_PATH)`, inherited `__CF_USER_TEXT_ENCODING`); every fallback returns the same clean base.
  The old provider init keeps compiling; its dictionary now means "inherited environment".
- **Consequence:** the fallback `PATH` is the system default only.
- ADR: [0007 amendment](decisions/0007-login-shell-environment.md#amendment-2026-10-29--clean-base-environment)

## 2026-10-29 — Redesigned UI merged (interim theme), round 4 directions pending user choice
- **Merged** `84efd2d`:
  - no title band;
  - every UI and terminal colour comes from asset colorsets mapped by `App/Theme/KiteTheme.swift`, so the round-4
    swap is a colorset edit;
  - the terminal follows the appearance;
  - real file icons;
  - Get Info truncation fixed;
  - a WCAG contrast guard test.
  - Supervisor verification: clean rebuild, 557 tests pass.
- **Ratified (Supervisor):** the additive theme API in CoreKit / TerminalKit (`TerminalTheme`, `TerminalANSIPalette`,
  `TerminalSession.apply(theme:)`). A previous Lead added it without asking; it is additive and tested.
- **OPEN, user decision needed (SLP rule 4, criterion relaxation):**
  - SwiftTerm 1.19.0 draws dim (SGR 2) text as a fixed 50% blend toward the background. On a light terminal background
    the maximum possible ratio is 3.95.
  - Measured: dim default text 3.77 (light) / 4.68 (dark); dim ANSI 1.95–2.68 (light) / 2.13–4.68 (dark).
  - The test currently asserts 3.0 for light dim text, so this is an unapproved exception until the user decides.
  - Round 4's "dim ≥ 5.06" assumed a dedicated dim colour, which SwiftTerm does not support without a dependency patch.
- **Pending live checks:**
  - focused accent selection;
  - unfocused selection grey (only 1.23 / 1.62 vs the sidebar);
  - the prominent button colour;
  - the row-pulse animation (not implemented).

## 2026-10-29 — User decisions: Kite Sky; dim-text exception approved
- **Round 4 direction B, "Kite Sky", chosen by the user** (also the Design Lead's and the Supervisor's recommendation).
  Tokens are in `docs/slp/reviews/design-ui.md` "Round 4". ADR 0016 becomes Accepted once applied.
- **APPROVED EXCEPTION (user, SLP rule 4): dim (SGR 2) terminal text** keeps SwiftTerm's 50% background blend.
  - Threshold for dim text on the light terminal: ≥ 3.0 instead of 4.5 (dark stays measured).
  - Numbers at approval time: dim default text 3.77 light / 4.68 dark; dim ANSI 1.95–2.68 light / 2.13–4.68 dark.
  - Non-dim text keeps ≥ 4.5 (ANSI) and ≥ 7 (default).
  - Re-check after the Kite Sky swap. The user may revisit after seeing it live.

## 2026-10-29 — Kite Sky applied and merged
- **Decision:** Kite Sky (round 4 direction B) merged to main; ADR 0016 Accepted. Supervisor clean rebuild: 574 tests pass (CoreKit 39, ProcessKit 69, GitKit 79, FileSystemKit 35, TerminalKit 40, App 312), lint clean.
- **Contrast (light / dark):** UI text 4.52 / 4.54; non-text 3.37 / 4.15; unfocused selection vs sidebar 1.69 / 1.78; terminal fg 14.31 / 14.52; lowest ANSI 7.02 / 7.05; dim default 3.07 / 4.51 (light uses the approved ≥ 3.0 exception; dim ANSI slots measured, not asserted, per that exception).
- **Test changes accepted:** Get Info wide minimum 600 → 560 (spec caps the card at 560); light-dim headroom check replaced by the approved ≥ 3.0 check.
- **Known deviations:** status capsules on the right; no chevron on highlighted recent row; no folder glyph on Open Folder…; regular-weight "Merge in progress"; dark hero greyer; extra tab-strip separator; `✻`/`⎿` font fallback. Live key-window checks still pending with the user.

## 2026-10-30 — Step 8 hardening (items 1–6) and cold-launch measurement method
- **Watcher restart:** `WorkspaceViewModel.start()` can run again after its task ends (window closed and reopened);
  git services are reused and only refreshed.
- **Logging:** error descriptions are `.private` — ADR [0021 amendment](decisions/0021-logging-policy.md).
- **File info service** moved to CoreKit (protocol, model, error) and FileSystemKit (implementation) — ADR
  [0022](decisions/0022-file-info-service-in-corekit.md). Folder picking/validating and the SettingsStore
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

## 2026-10-30 — Step 8 items 1–6 and Kite Sky polish merged
- **Verified by the Supervisor:** clean gate exits 0; 599 tests (CoreKit 42, ProcessKit 69, GitKit 79, FileSystemKit 38, TerminalKit 40, App 331). Probe: removing the `isRunning` reset makes `startAgainAfterTheViewTaskEndsWatchesAgainAndAppliesEvents` fail (4 expectations); restored. Cold launch (Debug, new process, 3 runs): 161 / 168 / 308 ms, under the 1 s budget.
- **Open for the final review (item 7):** a `start()` that arrives before the cancelled run unwinds returns at once (theoretical race); `FileIconProviding` is still an App protocol (it returns `NSImage`); the `✻`/`⎿` glyph fallback needs a TerminalKit font-cascade change; the launch was not measured on a Release build or on macOS 14.

## 2026-10-30 — Step 9: one window per project (multi-window, like Xcode)
- **Decision (user, 2026-10-30):** each project opens in its own independent window; this supersedes "opening another
  project replaces the workspace" — ADR [0023](decisions/0023-multi-window-per-project.md); ADR
  [0018](decisions/0018-terminal-session-lifecycle.md) amended (sessions end when their window closes; ⌘T free because
  window tabbing is disallowed).
- **Design choices (Lead):** restore via our own `projects.open` list (the macOS default "close windows when quitting"
  disables SwiftUI restoration), `projects.lastOpened` migrated once then cleared; Welcome at launch with nothing to
  restore and after the last project window closes; pane sizes app-wide in storage but per-window state; teardown on
  `NSWindow.willCloseNotification`; a project window whose folder is gone reports to the Welcome banner and closes.
- **Lead verification:** clean gate exit 0; 617 tests (CoreKit 42, ProcessKit 69, GitKit 79, FileSystemKit 38,
  TerminalKit 40, App 349); only allowlisted warnings; cold launch 170 / 181 / 269 ms. Live two-window check by the
  Peer on a renamed-bundle copy (real defaults untouched). Review: `docs/slp/reviews/09-multi-window.md`.

## 2026-10-30 — Step 9 (multi-window) and step 10 (terminal input) merged
- **Verified by the Supervisor:** clean gate exits 0 after both merges; 645 tests (CoreKit 42, ProcessKit 69, GitKit 79, FileSystemKit 38, TerminalKit 66, App 351); lint and verify-pins pass. A stray `com.kite.app.livecheck` preferences file left by the step-9 live check was removed.
- **Step 10:** the user's `git push` → `git puâh` (OpenKey Telex) was NOT reproduced in 48 synthetic sequences, so it is still open and needs a live repro with the user. Fixed two real IME bugs: attributed `insertText` dropped, and Press-and-Hold not replacing the base letter. Symbol fallback (`✻`/`⎿`) works for regular weight only.
- **Pending user decision:** a SwiftTerm change (vendor patch or pin bump) for the 3 pt line gap and for bold/italic symbol fallback.
- **2026-10-30 update:** the user confirmed live that typing `git push` with OpenKey now works in the build with the step-10 fixes. Most likely cause (inferred, not proven): the dropped attributed `insertText` from the input method, fixed in `KiteTerminalView`. Marked resolved.

## 2026-10-30 — Themes: scope added; user decisions
- **Decision (user):** add configurable app themes plus a Settings window (themes were out of the original Phase 1 scope; the user asked for them).
- **Decision (user):** skip pen.dev, whose plan usage limit was reached. Implement directly and review offscreen renders of the real app.
- **Decision (user):** status-letter colours stay shared across themes; five light-mode letters get slightly darker, Kite Sky included (for example Added #1D7633 → #1C7332).
- **Palette source:** the design Lead's measured `themes.json` (6 themes × light/dark, 0 contrast failures). Themes: Kite Sky (default), Graphite, Paper, Fern, Dusk, High Contrast.
- **Also merged:** the step-12 fix for a real race (a stale listing result after a context or option change during the first listing), which was the root cause of the flaky `fileEventRefreshesGitAndOnlyTheAffectedLoadedFolder`; 660 tests.

## 2026-10-30 — Scope added by the user: tree context menu and code editor
- **Decision (user):** a full context menu on the file tree: Reveal in Finder, Open with Default App, Copy Path, Copy Relative Path, Open Terminal Here, New File, New Folder, Rename, and Move to Trash (with a confirmation dialog, §5).
- **Decision (user):** a code viewer **and editor** now. This reverses PROMPT-phase1 line 16 ("No editor yet"). It goes in the `EditorKit` package listed in CLAUDE.md §2. No new dependencies.

## 2026-10-30 — Step 15: code viewer + editor (EditorKit), Lead result
- **Text file I/O** is a CoreKit protocol (`TextFileServicing`) implemented in FileSystemKit (`FileManagerTextFileService`) — ADR [0025](decisions/0025-text-file-service.md). UTF-8 / UTF-16 with BOM; BOM-less NUL or invalid UTF-8 → binary; single-kind line endings normalized to `\n` and restored on save, mixed endings kept byte-exact; atomic save (temp file + `rename`) keeps permissions, writes through symlinks; extended attributes/ACLs are copied with `copyfile(3)` before `rename(2)` (since step 16), skipped when the volume does not support them (`ENOTSUP`/`EOPNOTSUPP`); any other copy error fails the save.
- **Limits:** `Limits.maxEditableFileSize` 2 MiB (above: read-only, no highlighting); `Limits.maxLoadableFileSize` 20 MiB (above: Get Info with a notice, not loaded).
- **Editor:** EditorKit `CodeEditorView` (TextKit 1 `NSTextView`, gutter, current-line band, tab/indent, find bar), lazy visible-range highlighting with layout-manager temporary attributes; 8 languages + plain text. Undo back to the saved text is clean. Editor font = the terminal font settings; `editor.wrapsLines` (false) and `editor.tabWidth` (4) settings.
- **Unsaved changes:** Save / Don't Save / Cancel when switching files, closing a window (an `NSWindowDelegate` proxy, `WindowCloseGuard`, in front of SwiftUI's delegate; other messages forwarded; original restored) and quitting (`NSApplicationDelegateAdaptor`, `.terminateLater`). Dirty state mirrors `NSWindow.isDocumentEdited`; title "<file> — <project>".
- **External changes:** clean → silent reload keeping selection/scroll; dirty → banner Reload / Keep Mine; deleted → notice, Save disabled.
- **Menus:** File > Save ⌘S placed after the New items (a group `after: .saveItem` is not shown once the routed ⌘W replaces `.saveItem`); Edit > Find… ⌘F added because SwiftUI's Edit menu has none.
- **Colours:** the editor follows the window's app theme; syntax roles from the theme's ANSI slots, comments from a new themed token `EditorComment` (6 themes × light/dark). Every role ≥ 4.5:1 on the background and the current-line band in all 12 scopes (min 4.79).
- **Lead verification:** clean gate exit 0, 1031 tests (CoreKit 53, ProcessKit 69, GitKit 79, FileSystemKit 95, TerminalKit 69, EditorKit 108, App 558); `make perf-editor`: open 1 MB 23.0 / 25.8 / 26.6 ms, keystroke in 10k lines 1.49 / 1.60 / 6.05 ms; `make perf-launch` 215 / 229 / 363 ms. Review: `docs/slp/reviews/15-editor.md`.

## 2026-10-30 — Step 16: project window restoration
- **Decision:** project windows set `NSWindow.isRestorable = false`; Kite's `projects.open` list is the only restore source.
- **Reason:** the system restored project windows without their URL, giving two windows per project after a relaunch.

## 2026-10-30 — Scope added by the user: editor tabs
- **Decision (user):** files open as tabs in the editor area.
- **Supervisor choices:**
  - VS Code-style preview tab: a single click opens or reuses one preview tab (italic title). Editing it, double-clicking, or pressing Return keeps it.
  - Opening a file that already has a tab focuses that tab.
  - Each tab keeps its own undo, selection, scroll and dirty state.
  - Open tabs are restored per project when the app relaunches.

## 2026-10-30 — Scope added by the user: search
- **Decision (user):** Quick Open (⌘P) finds files and folders by name with fuzzy matching. Find in Files (⇧⌘F) searches file contents across the project and opens results at the right line. This reverses the "search" item in the PROMPT-phase1 Scope OUT list (line 37).
- **Supervisor choices:** content search uses the git CLI that is already required (`git grep`, with a FileManager walk as the fallback in non-repo folders); there are no new dependencies. Results open in the editor tabs from step 18.

## 2026-10-30 — User decisions on step-17 open items
- **F10c:** before closing a terminal tab or window, or quitting, ask for confirmation when a process other than the idle login shell is running in a terminal (for example `claude` or `npm run dev`), as Terminal.app does. An idle shell closes without asking. This amends FR-TERM-06.
- **F8:** rewrite `TerminalEnvironmentMatchTests` so it does not depend on the developer's login shell (a fake shell with a temporary rc file), and keep it in `make test`.

## 2026-10-30 — User decision: no preview tab by default
- **Decision (user):** a single click on a file opens it in its own permanent tab, as in Xcode and JetBrains. The VS Code-style preview tab from step 18 is off by default. A Settings → General option "Use preview tab" turns it back on. This amends the 2026-10-30 "Editor tabs" choice.
- **Reason:** with the preview tab on, the user saw at most 2 tabs, because each single click replaced the preview. There is no tab limit; `Limits.maxRestoredEditorTabs` = 20 only caps the tabs restored on relaunch.

## 2026-10-30 — Scope added by the user: adjustable font size
- **Decision (user):** let the user make text larger.
- **Supervisor choices:**
  - View > Bigger (⌘+ / ⌘=), Smaller (⌘−) and Actual Size (⌘0) change the code font size of the editor and the terminal together. The change is live in all windows and is saved.
  - Settings shows separate Editor and Terminal sizes, plus a Sidebar text size (Small / Medium / Large), in the spirit of macOS's sidebar size.
  - The size is clamped between named minimum and maximum `Limits`.

## 2026-10-30 — Step 24: review of steps 18–23 and fixes (Supervisor decisions)
- **Unicode case-insensitive search (R4):** `LC_ALL=C` stays for every git call (CLAUDE.md §5 is the user's). A
  literal, case-insensitive query with a non-ASCII character is rewritten into a POSIX ERE (`CaseInsensitiveLiteral`)
  instead of `-i`: alternation groups of each character's case variants, in NFC and NFD (bracket classes are
  byte-wise under `LC_ALL=C`, so `[đĐ]` would be wrong). Regex mode is unchanged; its case-insensitivity is ASCII-only
  inside repositories (documented in FR-SEARCH-05 and the regex toggle's help).
  - **ß/ẞ:** `ß` matches `ß`, `ss` and `SS` (Swift's `uppercased()` of `ß` is `SS`); capital `ẞ` (U+1E9E) is not reached
    from `ß`, so a query `ß` does not find `ẞ`, while a query `ẞ` finds all. Mixed-form characters (partly composed)
    are not matched. Accepted as a documented limit.
  - **Whole word:** git's `-w` is ASCII-only under `LC_ALL=C`; rewritten queries are post-filtered by
    `LineMatchLocator` with Unicode boundaries, which now include combining marks (`\p{M}`), so a decomposed letter
    is not split. This also applies to the folder (non-repo) search. Accepted.
- **Output limit (R2):** `ProcessRunner.run(…outputLimit:)`; `git grep` stdout is capped at
  `GitKitLimits.grepMaxOutputBytes` (8 MiB, ≈ 4 KiB per record for the 2,000-result limit). On reaching it git is
  stopped, the incomplete record dropped, and the result marked truncated. Other callers: no limit (unchanged).
- **Secrets in search (R3), strictest option:** content search never reads `.env`, `.env.*`, `*.env`, anything inside
  `.ssh`, `*.keychain`, `*.keychain-db` (`ProjectPathRules.isSensitive`), even with hidden files shown and even when the
  file is open in the editor; hidden files are read only with "show hidden files" on. git gets exclude pathspecs, so
  it never opens them. **Sensitive root:** a project root that itself lies in such a folder (e.g. `~/.ssh`, a folder
  named `x.env`) finds nothing. Accepted.
- **Globs:** include/exclude globs are passed to `git grep` as pathspecs where git's semantics match (step 24 round D;
  see report 24), so a narrow glob does not fill the output budget with lines it would drop.
- **Timing tests (charter b):** timeouts and debounce wait on injected clocks (`ProcessTimer`, `DebounceClock`);
  the real FS-event 1 s budget moved from `make test` to the opt-in `make perf-fs` with the same budget.
- **Layout (charter a):** the main area takes only the height left and clips its bottom, so the tab strip and banners
  stay visible at the minimum window; no min size changed.

## 2026-11-02 — Resume: Phase 2 scope chosen by the user
- **Decision (user):** build the four ideas taken from OpenIDEA (Apache 2.0 — ideas only, no code copied):
  1. Search Everywhere: one field for files, actions/commands and settings, opened by double-⇧ like IntelliJ.
  2. JetBrains-style keymap.
  3. Tool windows toggled with number shortcuts.
  4. A public benchmark in the README.
- **Decision (user):** shortcuts should map like JetBrains.
- **Decision (user):** the Kite UI is still not good-looking enough, so the design gets another round.
- **Supervisor choices:**
  - Keymap presets "JetBrains (macOS)" (the new default) and "Kite classic" (current shortcuts), chosen in Settings → Keymap. All shortcuts still come from `ShortcutRegistry`.
  - Under JetBrains, editor line actions that JetBrains users expect — toggle comment (⌘/), duplicate line (⌘D), delete line (⌘⌫ in the editor), move line (⌥⇧↑/↓) — are added.
  - The design round produces critique and directions first, as offscreen renders and HTML mockups (pen.dev quota). The user picks before any code.

## 2026-11-02 — User decision: UI round 6 direction
- **Decision (user):** direction A "Native Pro" plus two details from B: a project avatar with the branch in the sidebar header, and pill-style terminal tabs. Syntax colours get their own token set, separate from the terminal ANSI palette. See `docs/slp/reviews/design-ui-r6.md`.
- **Plan (Supervisor):**
  - Round 1 is tokens only (syntax palette and surface hierarchy across the 6 themes), so it does not conflict with step 25.
  - The structural rounds (sidebar header, breadcrumb, tab styles, Settings) start after step 25 (keymap and tool windows) is merged.

## 2026-11-03 — CodeEdit design study
- **Decision (Supervisor):** study CodeEdit (MIT) for UI ideas and metrics only — no code, custom symbols, colour values or assets copied. Study: `docs/design/research/codeedit-study.md`. It feeds step 27 round 2. Its "Kite now" facts were read at `b559da8` (before round 1 tokens), so round 2 re-checks them on main.

## 2026-11-03 — User decisions: project rail (fast project switching)
- **Problem (user):** with many projects open, switching with ⌘` is slow; wants a sidebar of projects to click.
- **Design:** `docs/design/project-rail/` (pen file, 7 renders, `spec.md`).
- **Decisions (user):**
  1. Architecture: Option 2 in two steps — step A: rail UI on today's one-window-per-project model; step B: one host window that swaps workspaces in place, plus "Open in New Window".
  2. Rail lists open projects only (no pinning); recents through the clock button and ⌃⌘P.
  3. Default: collapsed (52 pt) and always visible, even with one project.
  4. Claude waiting while Kite is in the background: bell badge on the tile only (no Dock bounce, no notification).
- **Supervisor choices (from spec, not yet user-checked):** ⌥⌘1…9 go to project, ⌘`/⌘⇧` next/previous project, ⌃⌘P quick switcher. Must be checked against the step-25 JetBrains keymap table before coding.

## 2026-11-04 — User decision: replace SwiftTerm with Kite's own terminal
- **Decision (user):** stop depending on an outside terminal library for security reasons. Write Kite's own terminal (PTY + VT/xterm emulator + AppKit renderer) inside TerminalKit, with no third-party code. Keep SwiftTerm behind a switch until the own terminal runs Claude Code, vim, htop, less and git well, then remove SwiftTerm and its pin.
- **Why (user):** worry about supply-chain risk. Facts checked at pin `464df52`: SwiftTerm has ~41k lines in 77 files; its `Package.swift` also resolves swift-argument-parser, swift-docc-plugin and runs a build-time `SwiftTermBuildInfoGenerator` plugin; it has OSC 52 clipboard handling and opens links via `NSWorkspace.shared.open`. No network APIs found in its sources (grep for URLSession/Network).
- **Plan (Supervisor):** first an architecture ADR + spec + test plan (no code), then implementation in steps. Security defaults: OSC 52 clipboard write off, links open only on ⌘-click, titles sanitized, bracketed paste.
- **ADR:** [0031](decisions/0031-own-terminal-emulator.md) (Proposed). Spec: [`spec/terminal-emulator.md`](spec/terminal-emulator.md). Plan T1–T20 and questions Q1–Q15: [`slp/briefs/T0-own-terminal-plan.md`](slp/briefs/T0-own-terminal-plan.md).

## 2026-11-04 — Own terminal: answers to plan questions (T0)
- **User:** Q6 Unicode width data — download `EastAsianWidth.txt` and `emoji-data.txt` once from unicode.org (dev time, data only) and commit them with their licence; the app never fetches anything. Q2 OSC 52 write — off by default, opt-in in Settings; clipboard read never.
- **Supervisor (delegated, plan recommendations):** Q1 scrollback 10,000 lines, setting, 64 MiB cap per tab; Q3 left Option = Meta, right Option composes; Q4 decide kitty keyboard after T16; Q5 `file://` ⌘-click opens in editor inside project, else reveal in Finder, never launch; Q7 spawn fallback = own small C target; Q9 engine switch visible in Settings as beta; Q10 visual bell; Q11 ask before multi-line paste when bracketed paste is off; Q12 reflow required; Q13 performance targets accepted as stated in ADR 0031; Q15 sixel, kitty graphics, bidi, 132-column dropped.
- **Still open (user):** Q8 Claude Code recordings (asked again in plain words; needed only at T16); Q14 CLAUDE.md §2 wording at T20.

## 2026-11-04 — T-sec merged: SwiftTerm clipboard, links and titles hardened
- OSC 52 writes blocked (no opt-in for SwiftTerm; the own terminal gets the opt-in), OSC 52 reads answer nothing, links open only on ⌘-click and only `http`/`https` (all `file:` links blocked: some file types run code), titles stripped of control/bidi characters and capped at 256. ADR: `docs/decisions/0032-terminal-clipboard-links-titles-hardening.md` (renumbered from 0031 at merge; 0031 is the own-terminal ADR, 0030 is reserved for step 25).
- Not live-checked: whether `currentEvent` is the ⌘ mouse-up when SwiftTerm asks to open a link (fails safe: links would not open).

## 2026-11-04 — Project rail step A merged
- Rail (52 pt, always visible) with avatar tiles, git-dirty / terminal / Claude-running badges, popover, context menu, "+" and recent-projects footer, ⌥⌘1…9 (to be added to both keymap presets when step 25 merges). Review: `docs/slp/reviews/28-project-rail-a.md`.
- **Supervisor decisions:** High Contrast avatars darkened to ≥ 7:1 (no exemption); two Kite Sky values deviate from the spec for contrast (recorded in the spec); the dark active plate stays as designed (`RailActive` #29364A, matches design render 02). Claude detection by a `claude` path component of the resolved executable; npm installs (`node …/cli.js`) and the "waiting" bell are not done (bell comes with the own terminal).

## 2026-11-05 — Own terminal T1–T3 merged; approved exception for the PTY open lock
- T1 `TerminalCore` target + import lint; T3 UTF-8 decoder and VT500 parser (125+ fixtures, bounded fuzz 4,000 inputs); T2 round A PTY spawn via own C target. SwiftTerm stays the default; the app does not use the new code yet.
- **Approved exception (user):** one process-wide, data-free `pthread_mutex` around `posix_openpt` (macOS kernel race, errno -6), despite CLAUDE.md §3 "no global mutable state". Recorded in ADR 0031 D2.

## 2026-11-05 — Batch merge: T9A, T2B, T4+T6, T5, backlog fixes (step 29), rail extras (28b)
- Supervisor clean gate on merged main `b49ef5a`: exit 0 — CoreKit 84, ProcessKit 72, GitKit 150, FileSystemKit 160, TerminalKit 202, TerminalCore 209, EditorKit 135, App 981.
- **Accepted Lead decisions:** T9A Ctrl wins over a composing Option; T5 recording format `.termrec` (line text) under `TerminalKitTests/Fixtures/sessions` (spec said `.ktrec` JSON); T4/T6 screen rules listed in their reviews (pending wrap, soft hyphen width 0, scrollback only from the normal screen with region at row 1, RIS clears / DECSTR keeps scrollback); F10b keeps raw path bytes, file URL from invalid bytes not possible on SDK 27 (index-only rows keep Open/Reveal disabled); rail expanded raises the window minimum to 800 pt.
- **Open:** worst-case scrollback 45.5 MiB > 40 MiB target (measure in T17, Release); low screen-fuzz counts (raise in T18); `git ls-files`/`git grep` parsers still strict UTF-8; htop/fzf recordings skipped (not installed).

## 2026-11-05 — T7 merged; Floating Glass decisions (user)
- T7 (modes, replies, OSC 0/2/7/8/10–12, OSC 52 denied by default, `HyperlinkOpenPolicy`, replays) merged. Supervisor gate: exit 0; TerminalKit 208, TerminalCore 354, App 981. Lead decisions accepted as in `docs/slp/reviews/T7-modes-replies-osc.md`.
- **User (Floating Glass open questions):** no avatar in the sidebar header (rail shows it); own "Transparency" toggle in Settings → Appearance (default on; system Reduce Transparency still forces flat); rail hover popover becomes the opaque level-3 card. **Supervisor:** 1 pt `PanelStroke` around a focused selection in dark Kite Sky / HC; shared `StatusModifiedText` token.
- **Navigator (user):** Files and Changes only; search only through ⇧⌘F / ⌘3 popup and double-⇧.
- **Open:** flaky `PseudoTerminalExitTests.naturalExitFiresOnExitOnceWithStatus` (failed once in a Peer run).

## 2026-11-05 — Step 27 Floating Glass piece A (Supervisor)
- Temporary: the shell material is drawn twice (NavigationSplitView's own sidebar surface + our shell) until Kite's own split view replaces NavigationSplitView after step 25 merges.
- Minimum window stays 640×420 (800 wide with the rail expanded); Fable spec's 1040×640 not adopted.
- Launch measured on a renamed copy (`com.kite.app.livecheck.fga`) by PID: 183 / 242 / 770 ms (min/median/max).

## 2026-11-05 — T13 reflow merged; PTY exit flake fixed (test-only)
- Supervisor gate on main: exit 0 (TerminalCore 387, TerminalKit 327, App 981); `PseudoTerminalExitTests` looped 30/30 green by the Supervisor.
- Accepted Lead decisions (`docs/slp/reviews/T13-reflow.md`): full-screen grids anchor at the bottom and pull rows back from scrollback on widening, otherwise top-anchored; a whole-row erase ends the continuation above; a wrap-padding mark (4 T4 goldens changed, replay goldens unchanged); exact round-trip fuzz only for full-screen inputs; content more than rows−1 below the anchor is dropped on reflow. Reflow of 10k×120 ≈ 0.35 s debug — measure in T17.
- Step 27 piece B: `sidebarMinWidth` 220 (Vietnamese navigator), `mainAreaMinHeight` 144; NavigationSplitView divider hidden by alpha 0 on its AppKit subview (temporary until Kite's own split view); doubled-shell seam not verified live (no Screen Recording permission in the agent environment) — user to look when it ships.

## 2026-11-05 — T10 merged: Kite terminal selectable as beta
- Settings → Terminal → "Kite terminal (beta)" (default off = SwiftTerm), Option-as-Meta (default left), scrollback lines (default 10,000). New tabs only. Supervisor gate on main: exit 0 (TerminalKit 367, TerminalCore 387, App 1002).
- Not checked live by agents (screen locked / no Screen Recording). The user is the first live check.

## 2026-11-05 — Editor scroll origin semantics (step 27 C-F1)
- `EditorViewState.scrollOrigin` now stores the offset from the clip view's leading origin (the gutter ruler makes that origin −39 pt), and restores with x constrained. Fixes a race (2–7 of 30 windows, any theme) where a tab left before its first layout restored (0,0) and hid ~4 characters under the gutter. Stored x in old saved state is reinterpreted as an offset; no migration needed (restores to the leading edge).

## 2026-11-05 — Step 25 merged: JetBrains keymap, tool windows, Search Everywhere, Find in Files popup
- Presets JetBrains (macOS, default) and Kite classic (Settings → Keymap); ⌥⌘1…9 go to project in both. Line actions, Replace, Go to Line, Recent Files; tool windows (⌘1 Files, ⌘9 Changes, ⌥F12 terminal); Search Everywhere (double-⇧); Find in Files as a popup (⇧⌘F / ⌘3); sidebar Search segment removed (user). ADRs 0030, 0033, 0034.
- Product races fixed on the way: ⌘= alias dropped during key search (A1-2), divider move clamped at minimum width (M2-1), hidden sidebar column briefly un-collapsed (M2-2).
- Supervisor gate on merged main: exit 0 — 2,639 tests (App 1255, TerminalKit 369, TerminalCore 387, EditorKit 162).
- Open: no live checks; ⌘3 still titled "Search Tool Window" in Keymap; popup close does not restore text-field focus; rail hides with the sidebar (owned by step 27).

## 2026-11-05 — T11 + T12 merged (terminal mouse, selection, paste, links, find)
- Supervisor gate on main: exit 0 (TerminalKit 490, TerminalCore 503, App 1255). Lead decisions accepted as in `docs/slp/reviews/T11-mouse-selection-paste.md` and `T12-links-find.md`: paste over 512 KiB refused (not truncated); without bracketed paste any line break asks first (Q11); `file://` resolves symlinks then opens in editor inside the project, reveals outside, never launches; find capped at 10,000 matches.
- Not yet wired in App: ⌘F/⌘G for a focused terminal (EditorCommands disables Find without an editor document), `linkHandler`/`projectRoot`, `scrollsToBottomOnInput` setting. Next: wiring step.

## 2026-11-05 — Floating Glass piece D (Supervisor accepts)
- Rail expand animates with the spec §8 spring (response 0.3, damping 0.9) instead of easeInOut 0.2 (Reduce Motion still cross-fades). Theme picker is one row of 6. Claude sparkle white in every theme (token removed). Selection edge (1 pt `PanelStroke`) in every dark theme and High Contrast. Sidebar empty states top-anchored.
- Deviations accepted: Welcome recents without branch (would cost one git call per project), no Fonts group (existing Text size group kept), Appearance/Terminal panes scroll at 520 pt.

## 2026-11-05 — T12w merged (terminal wired into App)
- ⌘F/⌘G/⇧⌘G/⌘E work with the Kite terminal focused (`FindMenuRouter`; editor behaviour unchanged). ⌘-click `file://` inside the project opens Kite's editor at the line (`#L12`, `#12`, `#12:3`, `#L12C3`); `projectRoot` added to CoreKit `TerminalConfiguration` (additive). Setting `terminal.scrollToBottomOnInput` (default on). Accepted Peer change: the terminal find field passes menu find validation to the view.
- Supervisor gate on main: exit 0 (App 1272, TerminalKit 505). Open: ⌘-click does not bring the project window to front; `path:12` text links not parsed; not checked live.

## 2026-11-05 — Terminal scrollbar hidden at rest (user request)
- Both engines: SwiftTerm's built-in scroller hidden from Kite's subclass (no patch, pin unchanged), grid uses full width; one shared knob-only scroller (`.legacy` style with track drawing off — an `.overlay` scroller outside `NSScrollView` draws an opaque track), shown on scroll / pointer near edge, fades, follows the system "Show scroll bars" setting live. Supervisor gate on main: exit 0 (TerminalKit 532, App 1272). Not checked live.

## 2026-11-05 — Step 27 Floating Glass round 2 merged
- **Decision:** Merged round 2 (pieces A–E, our own split view, ADR 0035) into main.
- **Supervisor clean gate:** exit 0. App: 1384 tests in 248 suites passed.
- **Deleted step-25 split-view helper suites:** replaced by `WorkspaceColumnsCoordinatorTests`.
  - Mutation proofs: removing retry-until-widened, hold-while-hidden, or the stored width each makes a test fail.
  - Rail scenarios: 20 of 20 runs pass in the full hosted App suite.
- **Fable review:** every screen passes offscreen.
  - Must-do: a live check of vibrancy and shadows. Screen Recording is unavailable, so this is not verified live.
  - Round-3 polish:
    1. the scope pill uses AccentSoft;
    2. the Settings segmented track in light mode;
    3. a constant for the Find popup width, with an 80 pt margin;
    4. the terminal find bar on a card;
    5. the Claude sparkle and the Recents branch;
    6. status letters in the tree;
    7. re-render the expanded rail and the focus ring.

## 2026-11-06 — Step 27 Floating Glass round 3 merged
- **Decision:** Merged round 3 polish into main:
  - scope chip on AccentSoft;
  - Settings chip state;
  - `Layout.findPopupWidth` 840, capped at window − 160;
  - find bar on the level-3 card (Kite engine);
  - Claude sparkle on the terminal pill;
  - Recents branch line;
  - tree status letters;
  - Settings switch focus ring as a whole capsule.
- **Supervisor clean gate:** exit 0.

  | Package | Tests |
  |---|---|
  | CoreKit | 86 |
  | ProcessKit | 72 |
  | GitKit | 150 |
  | FileSystemKit | 160 |
  | TerminalKit | 539 |
  | TerminalCore | 503 |
  | EditorKit | 167 |
  | App | 1410 |

- **Perf (Lead, 3 runs before and after):** within noise; 120 Hz held.
- **Accepted gaps:**
  - SwiftTerm's find bar is not restyled until T20. Restyling it would drop regex, whole-word and the match count.
  - No focus ring on editor tab chips or terminal pills: they do not take keyboard focus.
  - Untracked files show "U", consistent with the Changes list.
- **CoreKit:** `TerminalTheme.findBar` is additive and optional.
- **Not verified live:** vibrancy, shadows and hover (no Screen Recording).

## 2026-11-06 — T17 terminal performance merged
- **Decision:** Merged T17 (B1–B5) into main. Every ADR 0031 D10 target is met in Release (Lead's 3 runs; table in `docs/slp/reviews/T17-performance.md`):
  - core throughput: 167 MB/s plain, 56 MB/s mixed;
  - `cat` 50 MB: 0.73 s;
  - longest main-thread stall: 30 ms or less;
  - keystroke to glyph: p99 1.9 ms;
  - one-line scroll: 0.9 ms, redrawing only the changed rows;
  - scrollback, every cell styled: 31 MiB;
  - idle CPU: 0.08 %;
  - new tab: 5.8 ms on the main thread.
- **Supervisor clean gate:** exit 0.

  | Package | Tests |
  |---|---|
  | TerminalKit | 598 |
  | TerminalCore | 538 |
  | App | 1410 |

- **Not verified live:** the IOSurface layer contents (orientation, colours, live resize).
- **Follow-up required before T15:** IOSurface memory (up to 3 surfaces, about 76 MB per view at 200×60 @2×).
  - Hidden or background tabs must release their surfaces.
  - Measure with `make perf-memory`.

## 2026-11-06 — T17-mem merged
- **Decision:** Merged T17-mem into main. Terminal views that are hidden, in a background tab, minimised or occluded now release their IOSurfaces. An edit copies only the dirty rows.
- **Memory (Lead, Release, 3 runs, medians):**

  | Case | Before | After |
  |---|---|---|
  | 10 tabs, 1 visible: `phys_footprint` | 486 MiB | 24 MiB |
  | Occluded or minimised window | 49 MiB | 0 |
  | edit-real | 0.85 ms | 0.49 ms |

- **D10 targets** still met.
- **Supervisor clean gate:** exit 0 (TerminalKit 619, App 1410).
- **Open:** a live check of whether one blank frame shows when a window comes back from occlusion or minimise, plus T17's live checks. A visible view still holds up to 3 surfaces, about 73 MiB: dropping the idle spares measured worse.
- The worktree is kept because the same Lead continues with T15 → T14 on the branch.

## 2026-11-06 — T15 terminal accessibility merged
- **Decision:** Merged T15 into main.
  - The terminal grid is now a text-area accessibility element, with a localized label (EN/VI).
  - Line and range queries work, and screen geometry comes from the view only.
  - Change notifications are throttled to at most one per 500 ms, plus one trailing post.
  - New output is announced only while VoiceOver runs and the view is on screen, its window key and the view focused. Announcements are capped at 500 characters, and the user's own typed echo is not announced.
- **Performance:** render perf stays within noise of T17-mem.
- **Supervisor clean gate:** exit 0 (TerminalKit 655, App 1410).
- **Evidence gaps:**
  - No mutation checks were run. The Supervisor requires them in T14's round for the T15 throttle and the announcement gating.
  - The selected text has a `\n` at soft wraps, which Copy does not; this is to be fixed in T14's round.
- **Not verified live:** VoiceOver line navigation on a single element without children.

## 2026-11-06 — T14 merged (with T15 follow-ups)
- **Decision:** Merged T14 into main.
  - Focus reporting (mode 1004) is now tested through real key and resign-key notifications.
  - `CSI ? u` followed by DA1 gets only the DA1 reply, in core and in a real `sh` session.
  - No product bug was found. The kitty keyboard protocol is not implemented; it waits on Q8.
- **T15 follow-ups:**
  - Mutation checks (a)–(d) each make tests fail.
  - The accessibility selected text now goes through the Copy path.
  - `TerminalGridView.swift` was split by a pure move to 242 lines.
- **Supervisor clean gate:** exit 0. TerminalKit 664, TerminalCore 543, App 1410.
- **Still not verified live:** focus reporting with vim or Claude Code, VoiceOver line navigation, one blank frame after occlusion, and IOSurface orientation, colours and resize.
- **Next on the terminal track:** T16 needs approval of the Claude Code recordings (Q8), then T18–T20.

## 2026-11-06 — Q8 answered: Claude Code recordings stay local
- **User answer:** recordings may be made, but only kept on the user's machine.
- **Decision for T16:**
  - Recordings live in a gitignored folder and are never committed.
  - Replay tests that need them run locally only, and are skipped cleanly when the files are absent.
  - The procedure and the recorded result go in the T16 review.
  - Recordings use a throwaway project and are scrubbed (e-mail, names, paths, tokens) before use.

## 2026-11-06 — T18 terminal hardening merged
- **Decision:** Merged T18 and its fix round 4 into main. Every TE-SEC item is Verified; see `docs/slp/reviews/T18-hardening.md`.
  - The independent reviewer found no High findings.
  - 3 Medium and 8 Low findings were fixed, each with a regression test and a mutation check:
    - a feed parse slice of 16 KiB plus a work bound (worst lock hold dropped from 9.2 s to about 14 ms);
    - URL trimming made linear;
    - a reflow line cap;
    - a cap on waiting replies;
    - log labels;
    - sanitised spawn-failure text and process names;
    - a PTY size clamp;
    - safe accessibility ranges.
- **Supervisor-approved choices:**
  - REP in insert mode is capped at 5 screens of work.
  - The lint forbids initialisers called with `contentsOf:`.
  - An internal pasteboard seam was added (default `.general`).
  - The bell rate limit is N/A until Q10.
- **Fuzz:** 10 minutes, 9.0 M inputs, 0 crashes and 0 hangs. D10 perf targets still hold.
- **The first gate on main failed under load 21.** Six real-PTY session tests and one long-fuzz wall-time assertion failed. Both were test bugs:
  - the wall-clock waits expired while the main actor was backlogged by other suites;
  - the fuzz watchdog measured thread scheduling, not the runner.

  The waits are now event-based (`ObservedChange`) with a 1-minute suite time limit. Proof: 10 of 10 runs pass at load 33–133, against 0 of 3 before the fix.
- **Supervisor clean gate after the fix:** exit 0. TerminalKit 680, TerminalCore 572, App 1410.

## 2026-11-06 — User requests: UI text size, git management (step 28, step 29)
- **Step 28, UI text size.** The user asked for a choice of UI text size in Settings › Appearance (Small / Medium / Large / Extra Large) that applies to the whole UI. The terminal and editor keep their own font sizes.
- **Step 29, git management.** The user reported that "main" appears twice and clicking it does nothing. The user chose the scope **branches + diff + commit**:
  - a branch popup (from a click on the branch name) to search, switch and create branches;
  - a per-file diff view;
  - stage and unstage, plus a commit message and commit, in Changes.
  - Destructive actions such as discard always require a confirmation (CLAUDE.md §5).
  - **Out of scope:** fetch, pull, push and remote branches. The app's no-network rule stays in force.
  - **Switching with uncommitted changes:** carry them like `git switch`. If git refuses because of conflicts, show the error and offer "Stash and switch" behind a confirmation.
  - **UI:** remove the duplicate branch line in Changes. The branch under the project name becomes the clickable entry point.
- **Plan:**
  1. Step 29 starts with a Fable design spec (branch popup, diff view, commit area, confirmations) and the GitKit service layer in parallel.
  2. The UI Lead follows once the spec exists.

## 2026-11-06 — T16 local recorder, scrubber and replay merged
- **Decision:** Merged T16 into main, following Q8 (recordings stay local).
- **Build targets:**
  - `make run-termrec` launches a renamed recorder build: "Kite TermRec", bundle id `com.kite.app.termrec`, compiled with `-DKITE_TERMINAL_RECORDER`.
  - The recorder is absent from the normal build. A symbol gate in `make build` checks this.
- **Recordings:**
  - stored in the gitignored folder `recordings/`;
  - a lint gate and a pre-commit hook refuse any tracked recording;
  - `make scrub-claude` and `make replay-claude` are local only and fail loudly when no recordings exist.
- **User procedure:** `docs/slp/T16-recording-procedure.md`.
- **Latent bug found and fixed:** every captured environment variable was passed to terminal shells. Keys starting with `KITE_TERMREC_` are now dropped, with tests.
- **Supervisor clean gate:** exit 0. TerminalKit 731, ProcessKit 74, App 1410.
- **Still pending:**
  - the user's real recordings;
  - the Shift+Enter / kitty decision, taken from the `replay-claude` decision paragraph;
  - the TE-SEQ "Needed by" update;
  - judging the SwiftTerm vs Kite differences already visible on synthetic data: cursor after 1049, the 1004 report, the kitty reply, DA1/XTVERSION, the OSC 11 terminator.

## 2026-11-06 — Step 29 design accepted; user answers to Fable's questions
- **Design:** Fable's git management spec, tokens and mockups are committed in `docs/design/git/` (commit d3c80e8).
  - 13 new diff and commit tokens across all 6 themes; 456 contrast pairs, 0 failures.
  - Branch shortcut: ⌃⇧`.
  - `git.pen` is not saved yet. The user must press ⌘S in Pen on `docs/design/git/git.pen`; the tool cannot save it.
- **User answers:**
  1. Clicking a staged file shows the index diff: what will be committed, compared with HEAD.
  2. No "Undo" on the commit toast. Commit stays strictly non-destructive; Amend, which asks for confirmation, is the way to fix a commit.
  3. Hunk navigation is ⌥↓ / ⌥↑ in both keymap presets.
- **Stage hunk:** marked "later" in the spec, so it is out of step 29 unless 29A shows it is simple and safe.

## 2026-11-06 — Step 29A git services merged
- **Decision:** Merged the GitKit service layer into main.
  - New CoreKit protocols: `GitBranchManaging`, `GitDiffProviding`, `GitIndexManaging` and `GitCommitting`.
  - They are implemented in GitKit by the `CLIGit*Service` types, with pure `GitBranchListParser` and `GitDiffParser`.
  - The App does not use them yet; that is step 29B.
- **Behaviour:**
  - No stderr is parsed. Switch conflicts are found from the exit code plus a re-query (porcelain status ∩ `diff --name-only -z HEAD <target>`).
  - Destructive APIs have explicit names (`discardWorktreeChangesDestructively`, `deleteUntrackedFilesDestructively`), and every caller must confirm first.
  - There is no undo-commit or soft-reset API, and no hunk staging.
  - There are no network commands and no `--no-verify`.
- **ADR 0010 amendment (Supervisor):** `GitError.commitFailed(output:)` is the first error that carries git's stderr (hook output), as opaque data.
  - It is shown verbatim to the user in the commit area.
  - It is never parsed, never logged, and not part of `errorDescription` (tested).
- **Known limits:**
  - In repos with `core.precomposeunicode=false`, paths and branches stored decomposed cannot be addressed, because ProcessKit does not pass raw argument bytes. A test pins this.
  - A cherry-pick or revert in progress is not detected.
  - Tested only on git 2.56 and macOS 27.
- **Supervisor clean gate:** exit 0. CoreKit 92, GitKit 273, App 1410.

## 2026-11-06 — Step 28 UI text size merged
- **Decision:** Merged step 28 into main (ADR 0036).
  - Settings › Appearance › Text gets a "Text size" row: Small, Medium, Large or Extra Large, with factors 0.9, 1, 1.15 and 1.3. The default is Medium, which is pixel-identical to before apart from the new Settings rows.
  - One `UIScale` in the environment, with `FontToken` and `ScalableLength` tokens, scales the whole UI chrome live. Editor and terminal text keep their own sizes.
  - The step-22 sidebar size is relabelled "(relative)" and multiplies with the new scale.
  - The Settings window height goes from 560 to 600, after Fable's must-fix review.
- **Supervisor clean gate:** exit 0. App 1455.
- **Perf, open item:** recorded honestly, not as a pass.
  - The editor scroll interval and terminal work are within the before band.
  - The terminal-stream frame interval is above the before band (8.51–8.73 ms) in 3 of 6 branch runs, by up to 0.6 ms. Main alone measured 8.40–8.56.
  - The Lead found no mechanism: Medium resolves to the base values, and the grid does not read the scale.
  - **Follow-up:** about 5 alternating runs of `make perf-frames` on branch and main at the same load, before calling it noise.
- **Known limits and follow-ups:**
  - Standard AppKit controls stay at system size. The option is `.controlSize` at Large and Extra Large.
  - Fable's "later" items:
    - Small tiers collide: secondary and caption are both 10, tab and body both 11.5.
    - Scale the default sidebar and rail widths.
    - Settings tab chips need a minimum width of 72 pt.
    - Extra Large keycaps should be hint − 1.
  - Base renders are nondeterministic in two places: the Find in Files `scrollTo` timing, and sub-pixel edges.
  - Not checked live; not run on macOS 14.

## 2026-11-06 — Step 31 merged: project quick switcher (⌃⌘P)
- **Decision:** Merged step 31 into main (ADR 0038).
  - ⌃⌘P "Switch Project…" in both presets, with no clash in WebStorm's macOS keymaps. IDEA-only actions and WebStorm's bundled-plugin shortcuts were not read.
  - Quick Open-family card: open projects most recently activated first with the current one last, then recents. Missing folders stay until the user removes them (⌘⌫ with an empty field, or the row's menu).
- **Repair of a shipped feature:** double-⇧ Search Everywhere and the quit question's window activator were broken in real windows. `ProjectWindowView` rebuilt its observer when the workspace arrived, so `hostsWindow` was false for every window. Fixed with `singleContent`. All 1551 tests had passed because every test faked that matcher; `ProjectWindowViewHostingTests` now hosts the real view.
- **Popup family:** one size budget (`PopupGeometry`) keeps cards inside the minimum window with a side margin; the esc cap shows once, in the field row; Recent Files gives the keyboard back.
- **Also fixed:** the empty editor fits the minimum window (drops hints, then sentence, then plate). Welcome's missing-folder name is `SecondaryLabel` at full opacity (it was 2.3–3.8:1).
- **Correction to the 2026-11-03 rail choices and rail spec §4:** JetBrains' Next / Previous Project Window are ⌥⌘` / ⌥⇧⌘`, not ⌘`. ⌘` stays the system's window cycling; step B must not inherit that note.
- **Safety incident:** a live-check script addressed the copy through a System Events name lookup, which brought the user's own Kite to the front and read its window title. The frontmost guard aborted before any input. `docs/slp/README.md` "Live checks" now requires a renamed executable.
- **Open:** live A–K ran on the build before the `singleContent` move, not the final build. ⌃⌘P and double-⇧ are on the user's live list. Renders were reviewed by the Lead (12 of 94 from r3), not by Fable.
- **Process (user, 2026-11-06):** no Fable for design or render review. Agents hand over through files, with short hand-backs.
- **Supervisor clean gate:** exit 0 on `ffd1b9c`. App 1566, TerminalKit 732, TerminalCore 572, GitKit 273, EditorKit 167, FileSystemKit 160, CoreKit 92, ProcessKit 74. 0 restarts.

## 2026-11-07 — Step 29B merged: git UI (branch popup, Changes, commit, diff tabs)
- **Decision:** Merged step 29B (ADR 0037, ADR 0039, amendments to ADR 0010).
  - The branch under the project name is one button with a searchable popup: switch, create, and "Stash and switch" behind a confirmation.
  - Changes: staging, discard behind a confirmation, untracked files to the Trash.
  - Commit: 50/72 counter, ⌘↩, Amend behind a confirmation every time, no Undo, toast and line on success, `MERGE_MSG` prefill, identity hint, hook output verbatim and never parsed or logged.
  - Diff tabs: an `EditorTab` with `diff` set, not persisted; AppKit line view in EditorKit; unified and split; ⌥↓ / ⌥↑ in both presets; 20,000 lines with a longest main-thread gap of 4.9 ms.
- **Rules added:** `PopupGeometry.room` is the one height rule for anchored cards too. One card at a time; a running switch or stash keeps its card and every opener waits, so only Esc or Cancel stops git. A stale amend is refused.
- **Merge with step 31:** 28 of 60 minimum-window cases overflowed after the merge; all pass now.
- **Spec deviations:** listed in `docs/slp/reviews/29B-git-ui.md`.
- **Safety incident:** a Peer's test wrote to the system find pasteboard; its earlier value is lost. Tests now save and restore it.
- **⌘W after the find bar:** leaving the find bar for the Changes list or commit field kept `isEditorFocused` true, so ⌘W closed the diff tab. Fixed in `d00738a`, hosted tests only.
- **Open:** nothing checked live; the live check of 2026-11-07 could not run because the Mac was locked, so all stories are on the user's live list. Waiting for the user: toast and success line repeat each other; split find searches one column; ⌘W from the Changes list closes the project window (existing `CloseCommandRouter` rule). See the review's "Open for the Supervisor".
- **Supervisor clean gate on main `0c033ec`:** exit 0. App 2074, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 215, FileSystemKit 160, CoreKit 93, ProcessKit 74. 0 restarts.

## 2026-11-07 — Step 32 merged: find bar teardown deadlock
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

## 2026-11-07 — Step 33 merged: tool-window keys and new terminal tabs close an open card
- **Decision:** a tool-window key (`toggleToolWindow`), ⌘T, Open Terminal Here and the terminal "+" close an open popup
  card before they take the keyboard (`WorkspaceViewModel+CardYield.swift`). A running git card still keeps itself open.
- **Reason:** found by step 30 in a hosted test: the Terminal toggle took the keyboard while the card stayed open.
- **Test fix:** `CommitOutputFadeTests.aLongOutputFadesUntilItsEnd` failed 3 of 6 full runs. The fade reports a height
  before the commit area settles; the test now waits (bounded) for the same scroller lookup, then requires it as before.
  Assertions unchanged. Peer: 10/10 suite runs, 3/3 `make test` green. Report `docs/slp/reports/33-terminal-toggle-popup.md`.
- **Open:** one full run crashed in SwiftUI closing the trash alert in `FileTreeTrashKeyTests` (log
  `build/evidence/33/test-app-crash33.log`); not caused by this step, to be its own step.
- **Supervisor clean gate on main `4b1672b`:** exit 0. App 2082, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 216,
  FileSystemKit 160, CoreKit 93, ProcessKit 74. 0 restarts.

## 2026-11-07 — Step 34 merged: trash alert crash was a test teardown path
- **Decision:** `FileTreeTrashKeyTests` answers the trash dialog by pressing the alert's own buttons through
  `AppTests/Support/AlertSheetProbe.swift`, which also counts sheet ends done from inside a SwiftUI render pass. Test-only.
- **Reason:** answering through the view model while the alert is up makes SwiftUI order the sheet out during layout;
  the close animation then crashes the test host (SIGSEGV in the update cycle). Users always press the buttons, which
  closes the sheet from the button action. Repro: 10 of 10 runs failed before, 10 of 10 passed after.
  Report `docs/slp/reports/34-trash-alert-crash.md`.
- **Open:** other dialogs (terminate terminal, unsaved changes) not checked for the same test path; the test host keeps
  about 513 windows alive.
- **Supervisor clean gate on main `9550bce`:** exit 0. App 2082, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 216,
  FileSystemKit 160, CoreKit 93, ProcessKit 74. 0 restarts.

## 2026-11-07 — Step 35 merged: dialog test audit, no change needed
- **Finding:** apart from the two `FileTreeTrashKeyTests` cases fixed in step 34, no test answers a dialog through its view
  model while the dialog is up. Full-suite sheet census: 3 began, 3 ended, 0 from a render pass. A scratch probe could
  trigger the hazard only through the model, never with the buttons or the ⌘Q replace path, so no user path was found.
  Report only (`docs/slp/reports/35-dialog-test-closes.md`); no code changed, so no Supervisor gate was run.
- **Open:** the test host keeps about 752 closed windows alive (test windows, 163 private `SPRoundedWindow` and find-bar
  overlays); holder not traced. 463 "NSHostingView is being laid out reentrantly" log lines in one full run.

## 2026-11-08 — Step 30 merged: render determinism and UI text size, pass with exceptions
- **Result accepted by the user as "pass with exceptions"; the target of 0 differing files was not met.** Merge `8a37f3c`.
- **Exception 1 (user, 2026-11-08):** 119 Medium files differ from every run of a main that differs from itself on 390 of 1719.
  On those files it is not proven that step 30 leaves the UI unchanged. List `docs/slp/decisions-inbox/30-accepted-119.txt`.
- **Exception 2 (user, 2026-11-08):** two partly drawn frames in 17 full branch runs, one file each, cause unknown:
  `discard-tracked-paper-extraLarge-light` (round 5) and `k-fif-popup-highContrast-dark` (round 2, window black from the
  top-left). On the merged tree: 1 in 7 runs. Five further runs were clean, which does not clear it. Whether it is the product
  or the harness is unknown. Full render runs keep counting it. Report `docs/slp/reports/30-partial-frame-rate.md`.
- **Decision:** text size stays as specified; Small differs from Medium mainly by layout. `.controlSize` not applied (ADR 0036 Q3).
- **Not verified:** Vietnamese merge pill is arithmetic only; no render shows the compact three-digit badge row.
- **Supervisor clean gate on main `8a37f3c`:** exit 0. App 2150, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 217,
  FileSystemKit 160, CoreKit 93, ProcessKit 74. 0 restarts. Evidence `build/evidence/30/` (ignored).

## 2026-11-09 — Four product calls decided by the Supervisor (delegated by the user)
The user handed these four to the Supervisor. To be built in step 39.
- **Commit success: toast only.** Remove the success line; the toast says the same thing and the commit shows in history.
- **Find in a split diff searches both columns.** Matches run in reading order: top to bottom, left before right on a row.
  Reason: searching one column reports "no results" for text that is on screen.
- **⌘W with focus outside the terminal and editor closes the active editor tab when one exists;** with no editor tab it stays
  the system's Close. Reason: from the Changes list, the diff tab is what a user means, and closing the whole project window
  is the costlier surprise. This changes the rule in `CloseCommandRouter` accepted at step 7c.
- **Q10, terminal bell: visual only, no sound.** The tab flashes; a tab not in view keeps a mark until it is viewed; Reduce
  Motion gets the mark without the flash. Applies to both terminal engines, with the rate limit required by SEC-13.
  Reason: a bell from a background tab (Claude Code waiting) is useful, and a sound from many tabs is not.

## 2026-11-09 — Fixture names become neutral; Supervisor decides product and design calls
- **Decision:** rename `maple-web`, `calm-pond`, `harbor-lights` and `woodland-harvest-notebook-ink-compass-v2` in test data to neutral invented names (step 39).
  Reason: the screenshots feed the public website, and `calm-pond` matches the user's company.
- **PO decision, 2026-11-09:** the Supervisor decides product and design calls and reports them. Pushing, deploying and relaxing a test criterion still go to the user.

## 2026-11-09 — Step 37: ten visible defects fixed, merged at `d220f05`
- **User decisions:** item 2, hide the empty-editor content while the discard or amend card is open. Item 4, editor tab minimum 130 pt with tail truncation. Item 9, Settings height 794 at Extra Large only.
- **Supervisor decisions:** item 3, keep the scroller flash and add a 24 pt fade on rows cut at the trailing edge. Item 8, one-line hook title through a 3 pt title-to-× gap, because `.allowsTightening` changed nothing.
- **Lead decisions:** the fade applies to unified and split columns; the same badge fix on the project switcher (item 10b).
- **Open, reported to the user:** at Medium, editor tabs of `Sample1.swift` and `Sample8.swift` both read `Sample…`, so the digit that tells them apart is cut. A whole name needs about 150 pt. Kept at the user's 130.
- **Render check:** two full runs, 0 of 1751 files differ, 0 partly drawn frames. Against the step 30 reference 423 differ: 345 on the pre-made list, 30 new files, 48 off the list and explained: 16 `min-*discard*` (item 2 surface the list missed) and 32 branch popup files (one date cell; the fixture is dated from `Date()`; fixed-date work is in brief 39).
- **Not run:** the flash and fade during a real scroll, and the empty-state fade back, in the running app. Hook card at Small and Large: width probe only. Settings Terminal pane with a larger terminal font brings the cut back (0 pt spare at the default font).
- **Supervisor clean gate on main `d220f05`:** exit 0. App 2168, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 222, FileSystemKit 164, CoreKit 93, ProcessKit 74. 0 restarts. Evidence `build/evidence/37/` (ignored); render reference for the next step is `build/evidence/37/reference-r37-run1`.

## 2026-11-09 — Step 39: product calls and Vietnamese terminal, merged at `e7873be`
- **PO decision, 2026-11-09:** the Supervisor settles open decisions with the Lead without the PO; the PO only cares about the final output. Pushing, deploying and relaxing a test criterion still go to the user.
- **Supervisor decision:** editor tab minimum raised from the user's 130 pt to 155 pt, tail cut, so tabs that differ late in the name stay distinguishable. At Medium a selected `Sample8.swift` still reads `Sample8.sw…`; 157 would leave one tab at Small.
- **Lead decisions:** ⌘W needs the key project window and no card, and keeps the keyboard focus where it was, so typed text cannot land in a file. A context row counts once per column in split find. Bell interval 1 s per tab. A Vietnamese language sets `LC_CTYPE=UTF-8` and no `LANG`, because macOS has no `vi` locale (`locale -a`: 0). `Jane Example`, `alice` and `bob` stay as fake identities.
- **Bug fixed on the way:** SwiftTerm really beeped on each BEL; the bell is now visual only in both engines.
- **`git puâh` is not fixed:** 48 modelled sequences per engine did not reproduce it. Real input-method typing has not been tested.
- **Render check:** two runs, 1761 of 1763 identical, 0 partly drawn frames. Off the expected list, not relabelled: `ts-settings-keymap-large-dark` and `ts-sheet-settings-keymap` differ in run 1 only, at the search placeholder's text rendering (cause unknown); 12 unified `find-*` renders are 1728 px high against the reference's 1718. The Supervisor measured the main display's visible height at 862 pt (1724 px), one of the three heights seen for these renders, so the height follows the screen's visible area (test harness, not product). Whether Dock or display changes caused each value was not measured.
- **Not run:** real input-method typing, VoiceOver speech, bell motion, ⌘W with a real key window, a render on another day. Old names remain in `.pen` files and design PNGs (`.pen` was out of scope).
- **Supervisor clean gate on main `e7873be`:** exit 0. App 2197, TerminalKit 773, TerminalCore 572, GitKit 305, EditorKit 248, FileSystemKit 164, CoreKit 99, ProcessKit 80. 0 restarts. Evidence `build/evidence/39/` (ignored); render reference for the next step is `build/evidence/39/reference-r39-run1`. Report `docs/slp/reports/39-product-calls.md`.

## 2026-11-09 — Step 40: New AI Session, merged at `6829ac7`
- **PO request, 2026-11-09:** asked whether a New AI Session feature could be built. Supervisor's reading: a command that opens a terminal tab at the project root and runs the AI command-line tool. No chat panel, no session list.
- **Lead decisions:** the command is typed at the shell's first prompt, in the user's login shell, on both engines (first output, then 250 ms quiet, or at 5 s anyway; once only). `-c ...; exec` was rejected: it breaks on Ctrl-C and loses job control, which the foreground detection needs. A tool is looked up on `PATH`, then by one bounded `command -v` in the login shell (5 s), so an alias counts as found; an uncheckable first word or a timeout lets the shell answer. User keys cancel a pending command. ⇧⌘T in both presets; File menu after New Terminal Tab, because Kite has no Terminal menu. Settings value in General, because the Terminal pane is full at Extra Large. Restart gives a plain shell. A control character in the value is refused.
- **Render check:** two runs of 1875 files, 1779 of 1815 identical run to run. Against `reference-r39-run1`: 372 identical, 1292 where the only change is the new button's box, 63 on the named list, 52 new `ai-*`. Off the list, not relabelled: 36 `find-*` renders, 1724 px high in run 1 and 1728 in run 2 and the reference, the only run-to-run differences (same screen-visible-area cause as step 39; the change between runs was not observed directly).
- **Existing, not from this step:** `KeymapKeyDispatchTests` fails when run alone (⌃⇧= on `.kite`), including at `782ae62` before any app change; passes in `make test`. Settings → Keymap: the table's group box runs past the window bottom with no edge when a filter leaves few rows.
- **Not run:** the real app, the real key equivalent, VoiceOver speech, a real AI tool. Live-check steps 1–10 are in `docs/slp/reports/40-peer-2.md`.
- **Supervisor clean gate on main `6829ac7`:** exit 0. App 2230, TerminalKit 796, TerminalCore 572, GitKit 305, EditorKit 248, FileSystemKit 164, CoreKit 110, ProcessKit 95. 0 restarts. Evidence `build/evidence/40/` (ignored); render reference for the next step is `build/evidence/40/reference-r40-run1`. Report `docs/slp/reports/40-new-ai-session.md`.

## 2026-11-10 — Step 41: ready for daily use, merged at `dc891ec`
- **PO request, 2026-11-10:** keep going until Kite is complete (brief `docs/slp/briefs/41-daily-use.md`, then `41b-machine-independent-tests.md`).
- **Release:** `make release` builds an ad-hoc signed `build/release/Kite.app` (`codesign --verify --deep --strict` passes, 0.1.0 build 2) and raises the build number in `project.yml`; `make install` copies it to `~/Applications` and refuses while that copy runs. Agents never run `make install`. Not provided: Developer ID, notarization, DMG, auto-update (user's call).
- **Fixes:** Keymap table box ends with its rows; New AI Session dimmed with a "Checking" tooltip during the tool check; zero ahead/behind counts hidden ("↑1", nothing when in sync), VoiceOver matches; the commit message editor gets a scroller only when the message is taller than the field, so its first line stays whole; FR-KEY-09 lists New AI Session.
- **Tests independent of the machine (CLAUDE.md §8):** with an external display and a mouse attached, `NSScroller.preferredScrollerStyle` turns legacy about 1.5 s after the run loop starts, which broke TerminalKit pixel tests (230, 183, 164 issues at `3d7d5d9`; `main` failed too) and moved 447 renders. TerminalKit test hosts pin the scroller seam to overlay; the app test action gets `-AppleShowScrollBars WhenScrolling` (argument domain of the test host only); snapshot windows are pinned to 862 pt high. After: 800 tests, 0 issues in the gate and 6 more runs. No assertion relaxed. The machine was left as it was.
- **Render check:** two runs of 1885 files, 1824 of 1825 identical run to run (`ai-keymap-medium-vi-light`, a Keymap search-field box, off list). Against `reference-r40-run1`: 1766 identical, 59 on the written list, 10 new names. The 36 `find-*` size mismatches are gone.
- **Open:** `GridVietnameseTypingTests` `.coreGraphics` failed once (47 issues), not reproduced in 5 runs; cause not shown, no pin. `make perf-launch-release` and `make perf-memory` blocked for agents (no first-window line, no terminal session); the user runs them.
- **Supervisor clean gate on main `dc891ec`:** exit 0. App 2254, TerminalKit 800, TerminalCore 572, GitKit 305, EditorKit 248, FileSystemKit 164, CoreKit 110, ProcessKit 95. 0 restarts. Evidence `build/evidence/41/` (ignored); render reference is now `build/evidence/41/reference-r41-run1`. Report `docs/slp/reports/41-daily-use.md`; live-check steps there.

## 2026-11-11 — Step 42: terminal first and open in current window, merged at `44a47a9`
- **PO request, 2026-11-11:** the terminal is now the main tool, so design the UX so it can go full screen or be easier to read; and opening a new project should load it straight into the current window unless a setting says otherwise (briefs `docs/slp/briefs/42-terminal-focus.md`, `42c-open-in-current-window.md`).
- **Maximize Terminal:** state per project in `toolWindows.terminalMaximized` (list of project URLs), not in the shared layout keys, so restoring writes nothing and other projects are unaffected. ⇧⌘' (JetBrains preset) and ⇧⌘↩ (Kite classic). ⇧⌘F keeps it maximized. The button sits inline after New AI Session.
- **Zoom:** View > Bigger/Smaller/Actual Size act on the focused pane (terminal wins if both report focus; Actual Size resets only that pane; both when neither is focused). No line-height setting; the terminal panel has no fixed maximum height; no auto-expand when no file is open.
- **42c:** one window holds several projects, the rail is app-wide, default "Open projects in: Current window" (Settings > General). Switching rebuilds the shown project's views from kept view models (not hidden live view trees: two would publish two focused scene values and titles). A workspace's background work runs once per lifetime, owned by the window. Switching to a project in another window still moves that window to the current window's frame. No ⌥/⇧ one-time variant. At a cold launch, a folder from the Dock / `open -a` joins the first restored window (which window was key last is not stored).
- **Rail bell:** top-left 8 pt `AccentText` dot on the collapsed tile; `bell.fill` in expanded rows and the project switcher; while the terminal is maximized (rail hidden) a bell button in the header jumps to the first other project of the window that rang.
- **Overflowing terminal strip (Supervisor decision):** whole pills only, a 24 pt fade only on an edge with hidden pills and never over the selected pill, and an overflow button "»N" before "+" whose menu selects a hidden tab. Fixed before merge: a cut pill "● z" at minimum width.
- **Render check (Supervisor, main):** two runs of 1963 files, 1903 compared, all identical run to run. Against `reference-r41-run1`: 220 identical; the Lead classified every other file (1312 by the Maximize button, 126 by the avatar clip, 161 by new features, the rest on the expected list), none unexplained. Against the branch's last full run (before the strip fix): 33 differ, 32 in the strip band at minimum width, 1 `general-open-in-extra-large-en-light` with the "claude" text in its field 1–2 px lower (different build, same within one build; watched).
- **Seen, assigned to step 43:** pale unselected pills in light mode, English text in Vietnamese `mw-*` renders, `project.yml` shown as "Binary file", empty terminal in renders, ⎿ glyph fallback.
- **Not run:** the real app (live-check steps are in the report, for `build/live-check/kiem-tra.sh`), VoiceOver speech, real Dock drops.
- **Supervisor clean gate on main `44a47a9`:** exit 0. App 2395, TerminalKit 800, TerminalCore 572, GitKit 305, EditorKit 248, FileSystemKit 164, CoreKit 110, ProcessKit 95. 0 restarts. Evidence `build/evidence/42/` (ignored); render reference is now `build/evidence/42/reference-r42-run1`. Report `docs/slp/reports/42-terminal-focus.md`.

## 2026-11-11 — Step 44: editor essentials, merged at `8564bbd`
- **PO request, 2026-11-11:** plan what an IDE needs and build it part by part (roadmap `docs/slp/ROADMAP-ide.md`, brief `docs/slp/briefs/44-editor-essentials.md`).
- **Built:** bracket matching and auto-close, soft wrap, show whitespace, multiple cursors and select next occurrence, indentation/bracket folding, trim trailing whitespace and final newline on save, Markdown preview, image preview.
- **Settings:** editor options live in a new Settings > Editor tab; "Use preview tab" moved there from General (General keeps the file tree, projects and the AI session).
- **Save clean-up:** off by default, and never trims trailing whitespace in Markdown files (two trailing spaces are a line break).
- **Markdown preview:** ⇧⌘V in both presets (VS Code's key; Kite has no Paste and Match Style). It loads only images inside the project, after resolving symlinks, and opens external links only after a confirmation: no network, no reading outside the project.
- **Carets:** with several carets, auto-close is skipped and line actions act on the primary caret. Select Next Occurrence is ⌃G in JetBrains and ⌥⌘E in Kite classic (⌘D is Duplicate Line).
- **Folding:** the fold marker column is always reserved (+13 pt gutter, so no width jump on hover); open markers show on hover; folds are per tab and not persisted. Keys: JetBrains ⌘-/⌘=/⇧⌘-/⇧⌘=, classic ⌥⌘←/→ and ⌥⇧⌘←/→.
- **Known limit (Supervisor):** image tabs and preview images do not reload when the file changes on disk.
- **Render check (Supervisor, main):** run 1 complete, 2045 files, 0 restarts. Run 2 had 2 test-timeout restarts (`TerminalPolishSnapshotTests.terminalPanel`, `GitCommitSnapshotTests.area`) while another Lead built outside the lock, so it is missing 275 files. Of the files compared, 1702 are identical and 8 differ: all 8 are `p-tabs-overflow-*`, a step 42 timing defect where the strip is sometimes not yet scrolled to the selected pill. That defect goes to step 43. Against `reference-r42-run1`, the Lead's run had 1640 identical files, 82 new and 263 differing, all on the expected list or explained (17 Search Everywhere renders list the new Markdown Preview command).
- **Not run:** the real app (8 live-check steps are in the report), VoiceOver speech.
- **Supervisor clean gate on main `8564bbd`:** exit 0. App 2494, TerminalKit 800, TerminalCore 572, EditorKit 435, GitKit 305, FileSystemKit 170, CoreKit 110, ProcessKit 95. 0 restarts. Evidence `build/evidence/44/` (ignored); render reference is now `build/evidence/44/reference-r44-run1`. Report `docs/slp/reports/44-editor-essentials.md`.

## 2026-11-11 — N1b: Sparkle updater in the app
- **Sparkle 2.9.1 is the second dependency** (user-approved, brief N1): `exactVersion: 2.9.1` in `project.yml` on the
  app target only (no kit uses it), revision `066e75a8…` locked in `scripts/app-package-pins.resolved`, which
  `make verify-pins` checks together with `Packages/TerminalKit/Package.resolved` (a package locked in both must agree;
  an unlocked or moved package fails). Sparkle is never in `Packages/TerminalKit/Package.resolved` (no kit depends
  on it, `CLAUDE.md` §2). Cause, found by the Lead: when the generated project has no
  `project.xcworkspace/xcshareddata/swiftpm/Package.resolved`, Xcode's `-resolvePackageDependencies` writes the
  workspace pins into the first local package's lockfile, TerminalKit's. `make verify-pins` therefore copies the app
  lockfile into the project first, and fails if the resolve still changed TerminalKit's lockfile. Release-config
  bench builds pass `KITE_SPARKLE_FEED_URL=` so a bench run never checks the feed. `make audit` checks the Sparkle tag and OSV like SwiftTerm's. Reason: brief N1b
  requirement 1.
- **The app's one allowed network use is Sparkle's update check: the feed and the update download, nothing else**
  (no system profile; Sparkle's default). Reason: user decision, brief N1; `CLAUDE.md` §2 and §6 name it.
- **`SUFeedURL` and `SUPublicEDKey` come from the build settings `KITE_SPARKLE_FEED_URL` / `KITE_SPARKLE_PUBLIC_KEY`**
  (target settings in `project.yml`). The feed is set for Release only; Debug, tests, renders and previews leave it
  empty. The key is empty until the user pastes the public key of Sparkle's `generate_keys` into
  `KITE_SPARKLE_PUBLIC_KEY`. The real updater (`SparkleUpdateChecker`) starts only outside tests and only when both
  are set (`AppEnvironment+Updates`); otherwise there is none, Check for Updates… is disabled and Settings says updates
  are off in this build. Sparkle is never started without a feed, so it never shows its own error dialog at launch.
  Reason: no network in Debug, tests or renders; no Swift literal for the feed.
- **Kite's typed setting `updates.checksAutomatically` (default on) is the single source of truth for automatic
  checks:** written to Sparkle before `start()` and on every change (only when it differs: Sparkle reschedules on each
  write). `SUEnableAutomaticChecks` is `false` in Info.plist only so that Sparkle never shows its own first-launch
  "check automatically?" prompt; the setting then overrides it through Sparkle's defaults. Sparkle's default schedule
  (once a day) is kept; automatic download and install stay off (Sparkle's default), so the update alert always asks.
  Reason: brief N1b requirement 3.
- **No shortcut for Check for Updates…** (no `ShortcutAction`, not in `ShortcutRegistry`): neither preset has one.
  The item sits right after About Kite (`CommandGroup(after: .appInfo)`). Reason: brief N1b requirement 4.
- **No entitlement added.** Sparkle.framework is embedded and signed by Xcode like the app (ad hoc in `project.yml`),
  hardened runtime on; an unsandboxed app needs none of Sparkle's XPC services. Reason: brief N1b requirement 5.

## 2026-11-11 — Step 43: terminal daily polish, merged at `7238229`
- **Built:** terminal tab rename and restore after relaunch, tab titles and contrast, needs-attention mark, the strip shows and scrolls to the selected pill (no animation, which only advanced with display frames), "»N" overflow when tabs hide on both sides, the Changes chip counts files like the rail, the watch-failure banner. Report `docs/slp/reports/43-terminal-daily-polish.md`, review `docs/slp/reviews/43-terminal-daily-polish.md`.
- **Fixed on the way:** SwiftTerm cells are measured for the view's own window scale (with two displays the width followed the display that had keyboard focus; older than step 43). The `DiffFindBarTests` flake came from find suites racing on the machine-wide find pasteboard; a test trait now runs them one at a time, and that exposed a use-after-free in the diff finders, fixed.
- **Known limits (Supervisor):** SwiftTerm draws ⎿ without bold/italic. The find tests still write the machine-wide find pasteboard (the user's own state, `CLAUDE.md` §8); a private pasteboard is queued for after V1.
- **Supervisor clean gate on main `2725167`** (code as `7238229`): exit 0. App 2587, TerminalKit 816, TerminalCore 572, EditorKit 435, GitKit 305, FileSystemKit 170, CoreKit 110, ProcessKit 95. 0 restarts. `make release` exit 0 (build 3, not committed).
- **Render check (main):** two runs, 2073 files each, 0 restarts. run1 vs run2: 2012 of 2013 identical. `p-restore-settings-extraLarge-en-light` differs in a 99×30 area: a new step 43 render, not deterministic; it goes to N1 as a fix. Against `reference-r44-run1`: 336 identical, 31 new names (restore, rename, watch-banner), the rest classified by the Lead. Evidence `build/evidence/43/`; render reference is now `build/evidence/43/reference-r43-run1`.

## 2026-11-12 — V1a: deterministic renders, merged at `4337c78`
- **Product fix:** Settings text fields (the AI Session command and Keymap search) sometimes kept a height measured with a smaller font and drew the text 2 pt low. They are now an `NSTextField` wrapped for SwiftUI with an explicit height per text size, measured with `NSLayoutManager` (the ADR 0040 pattern). N1c's `remeasure` workaround is removed.
- **Harness fix:** popup and sheet captures wait until no layer still has its appear transform, and popup windows are captured only when two draws 50 ms apart match.
- **Evidence (Lead):** clean gate on `3fd7733`, App 2612 tests; two full renders, 2025 of 2025 identical. Report `docs/slp/reports/V1a-render-determinism.md`.
- **Open (Supervisor):** `e44a-softwrap-min-light` differed once in 7 partial runs, never in a full run. This is editor-only and low priority (the terminal comes first); it is watched in the 1.0.0 renders.

## 2026-11-12 — 1.0.0 candidate on main `7a3d877`
- **Supervisor gate:** `make release` exit 0, clean gate exit 0, 0 restarts. App 2612, TerminalKit 816, TerminalCore 572, EditorKit 435, GitKit 305, FileSystemKit 170, CoreKit 110, ProcessKit 95.
- **Renders:** two full runs, 2085 files each, 0 restarts. run1 vs run2: 2025 of 2025 identical. Against `reference-r43-run1`: 12 new `n1-updates-settings-*` renders, and `p-restore-settings-extraLarge-en-light` re-based (V1a). New reference: `build/evidence/V1/reference-v1-run1`.
- **Version:** no version commit. `make dist VERSION=1.0.0` sets the version and build number at build time and writes them into `project.yml` afterwards. Pasting the Sparkle public key into `project.yml` is a configuration change only; it is checked by `make verify-sign` and the dist run, not by a new gate.
- **Visible defect, not blocking:** in a build without an updater (no key), the "Check for updates automatically" switch looks enabled. 1.0.0 has a key, so this does not show there. Fixed in step 49 with the disabled-row style.
- **Still open for V1:** LC1 live run (needs an unlocked Mac), the user's one-time notarytool and Sparkle key steps, then `make dist VERSION=1.0.0`.

## 2026-11-14 — First release is 0.1.0
- **Decision (user):** the first public release is 0.1.0, not 1.0.0. `make dist VERSION=0.1.0` is accepted: `check-version` now requires the new version to be not lower than `MARKETING_VERSION`, and `write-marketing-version` is a no-op when equal.
- **Reason:** `project.yml` already has 0.1.0 and nothing was released; requiring a strictly greater version would have forced a bump past the user's chosen number. Duplicates stay blocked by `gh release view v<version>` in `dist.sh` and by `appcast-add` refusing a version already in the feed.

## 2026-11-14 — Separate `make notarize`
- **Decision (user asked):** `make notarize [DRY_RUN=1]` (`scripts/dist.sh notarize`) builds, signs, notarizes and staples the current version into `build/notarize/<version>/`, without Sparkle signing, appcast, gh, git or any write to `project.yml`. `dist` and `notarize` share `build_sign_notarize`.
- **Reason:** notarization could only be tried inside a full release; this tests the credentials without publishing.

## 2026-11-12 — Step 49: terminal depth (decisions taken during the step; merge entry follows the gate)
- **Shell integration (zsh only).** A `ZDOTDIR` wrapper in `Application Support/<bundle id>/ShellIntegration/zsh`
  sources the user's own files; after startup the user's `ZDOTDIR` (or its absence) is back, no `KITE_*` variable is
  left, `HISTFILE`, history options and prompt are untouched (hosted real-zsh tests compare with a plain session in six
  startup cases). Marks: OSC 133 A/C/D for row marks, plus OSC 633 A/C/D/E; the tracker reads 633 only. Reason:
  SwiftTerm (pinned, unpatched) keeps its own 133 parser and exposes neither exit code nor command text. Accepted
  side effect on SwiftTerm: a prompt always starts on a new line (zsh's `%` end-of-line mark no longer shows).
- **Signed marks.** OSC 633 C, D and E carry a per-session nonce (unset from the environment before any user file
  runs); unsigned 633 C/D/E are ignored, and a D only counts after the session's own C. Reason: a program that prints
  marks (a `cat` of a log, a remote shell with its own integration) must not add commands, finish a running one or
  paint failure bars. Limit: a same-user process can still read the nonce from the shell's initial environment.
- **Keys.** ⌘↑/⌘↓ (previous/next prompt) and ⌘K (Clear Terminal) in a new `.terminal` shortcut context, enabled
  whenever a terminal has focus (even without marks), so they never reach the running program; ⇧⌘H Command History
  is global; ⌃R stays the shell's.
- **Storage.** Command history: one JSON file per project (SHA-256 of the path) under Application Support, not
  UserDefaults (unbounded user data, one folder to delete); turning it off stops recording and keeps what is saved
  (Supervisor). Scrollback restore: plain text only, so no escape sequence can be replayed; the save time is kept in a
  header; off stops saving and deletes nothing.
- **Restore race (N10).** A tab the user opens while a restore is being checked wins (FR-TERM-18); the project's old
  record, and its saved output, go away with it.
- **Render harness.** `SnapshotRenderer` hides terminal views during the window pass and draws their own captures,
  because SwiftTerm drew outside its bounds with scrollback (ghost rows). The 52 `max-*`/`read-*` renders stayed
  pixel-identical to `reference-v1-run1`.

## 2026-11-14 — Step 49 merged to main (`5fa90fd`), main gate on `833d752`
- **Gate (clean, main `833d752`):** generate, build, test, lint, verify-pins exit 0, 0 `Restarting after`. Tests: CoreKit 113,
  ProcessKit 95, GitKit 305, FileSystemKit 170, TerminalKit 940 + 670, EditorKit 435, App 2703. The Release build has the
  Sparkle feed and public key (Release only; Debug has neither, `UpdatesWiringTests`).
- **Earlier run, not counted:** the gate before had one red test, `ToolWindowKeyOverCardTests` (searchEverywhere card,
  terminal focus), while test windows were being quit by hand; the suite passed 3 of 3 alone and the full rerun passed.
- **Renders:** two full runs, 0 restarts, 2121 files each; 2120 identical. The one difference,
  `popup-min-quickopen-extraLarge-dark`, is the editor tab strip scrolled one tab short in run1 (run2 matches the
  reference); an editor-area render flake like `e44a-softwrap`, queued with it, not from step 49. Against
  `reference-v1-run1`: 1929 identical, the rest the step 49 expected list (as the Lead's runs). New reference:
  `build/evidence/49main/reference-m49-run2`.
- **Also on main:** first release 0.1.0 (`make dist` accepts the current version), `make notarize`, the Sparkle public key.
- 2026-11-15: `make publish` (scripts/publish.sh; renamed `make release`, see the follow-up below) is the normal release: it prompts for the version, suggests the next patch from the local appcast clone (no network), checks the tree, confirms, runs `dist.sh dist` and commits `project.yml`. Reason: one command, no version typed into a Makefile variable. `make dist` stays for scripted use.
- 2026-11-15 (follow-up): the interactive release is `make release` (scripts/release.sh, tested by scripts/test-release.sh, override variable `KITE_RELEASE_DIST`); there is no `publish` target. The local Release build that `make release` used to be is now `make release-build` (`make install` still reads its `build/release/Kite.app`), and its script test is `make test-release-build-scripts` (scripts/test-release-build-scripts.sh), so the names do not clash. Reason: the user wants the short name for the command they type for a release.
- 2026-11-15: `make release` (scripts/release.sh) reads the latest released version online: the highest `vX.Y.Z` tag of the releases repo (`KITE_RELEASES_REPO`), via read-only `git ls-remote --tags --refs`, 15 s timeout, and suggests the next patch of the higher of that and project.yml; offline it says so and uses the local appcast clone. This is a script on the user's Mac, not the app: the app's no-network rule (section 6) is unchanged. Reason: the local clone was stale or missing on a fresh Mac. Tests use a stub (`KITE_RELEASE_LS_REMOTE`), never the network.

## 2026-11-15 — UX1 interaction fixes (audit `docs/slp/reports/UX1-interaction-audit.md`, report `docs/slp/reports/UX1-fixes.md`)
Budget for every click: about 100 ms to a visible result, no click eaten, no focus stolen or lost.
- **Supervisor decisions.**
  - UX1-17: after a successful commit, the keyboard goes back to the responder the commit field took it from (usually
    the terminal; else the focus fallback). A failed commit keeps the field focused.
  - UX1-19: the Find in Files debounce is 150 ms (`Timing`), and "Searching…" shows as soon as the query changes.
  - UX1-12: `acceptsFirstMouse` only on chrome that is clicked when coming back from another app: terminal pills, "+",
    the rail, tree rows and Changes rows. Never on the terminal or the editor text, where a first click must not type,
    place a caret or select.
  - UX1-14: fix only if a test shows the delay; otherwise it goes to the live check.
  - UX1-15: a tooltip that only repeats text shown in full is dropped. A tooltip stays when the text is truncated, or
    when it adds information (for example a path); icon-only buttons keep theirs.
- **Lead decisions.**
  - UX1-01: measured first. The `.id` rebuild of a project switch took about 162 ms in a hosted Debug window. Each
    claimed project's content is now kept alive in its own `NSHostingView` (`ProjectSlotHost`), with AppKit `isHidden`
    on every project except the shown one. A hidden project therefore has no hit testing, cursor rects, tracking areas
    or tooltips. The switch takes 88.8 ms (median, hosted Debug); an opacity-only version took 112 ms. Two extra kept
    projects cost about 23 MB resident. Scroll, selection and split sizes survive a switch.
  - UX1-02: each workspace records its focus owner (editor, Files, Changes, commit field or terminal) and restores it
    after a switch; when that owner is gone, `focusFallback()` is used instead.
  - UX1-03: one focus fallback (`ToolWindowsViewModel.focusFallback()`): the editor if it has a tab, else the terminal
    if shown, else the shown sidebar tool window. It is used by hide, Esc and maximize restore.
  - UX1-18: a tool-window key, ⌘T or Maximize pressed during a branch switch or stash is queued, and the last one runs
    when git ends. It is dropped if git ends on a card the user must read.
  - UX1-05: the anchored branch popup and Command History let an outside click through: the card closes and the click
    reaches the view under it. Centred, dimmed cards stay modal. UX1-06: a scrim is inert from the moment its card is
    dismissed. A dismissed card's late field never takes the keyboard (a real race, found through a flaky test).
  - UX1-11: the editor Info card is shown in a non-activating child panel (the 0db39ed pattern). It is an opaque card
    with no arrow; the editor keeps the keyboard, and a click elsewhere both closes the card and places the caret.
  - UX1-07/08: the Chrome rule. While the pointer is in a tab strip, widths stay fixed per slot; after a close or a
    stage, hover is rechecked from the real mouse location. A "+" clicked twice still moves by the new pill's width,
    as in Chrome.
  - UX1-09: stage or unstage of one plain row moves the row before git runs; a failure moves it back. Multi-row,
    conflicted and discard operations still read the status first.
  - UX1-10: New AI Session opens its tab at once and holds the command until the tool check answers. If the tool is
    not found, nothing is typed. The probe's answer is cached per tool and environment.
  - UX1-12, as built: SwiftUI's `allowsWindowActivationEvents`, behind `.takesFirstClick()`, on the pills, "+", the
    rail, tree rows and Changes rows; the terminal and the editor are untouched. An AppKit wrapper was rejected because
    the window hit-tests SwiftUI's own row cells, so a wrapper would have to take the rows' clicks, drags and menus.
    The API exists on macOS 15 and later only; on macOS 14 these views keep activate-only (the old behaviour).
  - UX1-14: no delay was found. A single click selects in about 42 ms on the tree and on Changes, against a 500 ms
    double-click interval. Nothing was changed; the test stays as a guard, and the live check repeats the measurement.

## 2026-11-16 — UX2 visual fixes (review `docs/slp/reports/UX2-visual-review.md`, report in `docs/slp/reports/UX1-fixes.md` §6)
- **UX2-01, minimum window [Lead, with Q2].** The sidebar gives way first (`SidebarWidthRule`, the same rule for drags
  and window resizes): it keeps the main area at 680 pt (80 terminal columns at the default font) and never goes
  below its own minimum. The minimum window width goes from 640 to 720 pt (half of a 1440 pt screen). Real terminal
  columns at the minimum: Medium 37 → 53, Extra Large 50 → 71. The sidebar's 480 pt maximum is now reached only from a
  1212 pt window.
- **UX2-22.** An unfocused selected row is an opaque chip: `PressedFill` composited on `ChipFill`. In High Contrast
  it is a tinted `SelectionUnfocused` chip. The native unemphasized selection no longer shows through.
- **UX2-23/38/27.** A switch that is off, or disabled, has a neutral track; the accent is kept for on. A switch
  disabled by a parent setting shows off.
- **UX2-35.** The "Kite terminal only" rows are disabled while the engine is SwiftTerm; their values are kept.
- **UX2-24.** The disabled Commit button is a neutral plate. The reason is in its tooltip and, for conflicts or nothing
  staged, on a line under the button.
- **UX2-51/52.** High Contrast gets a visible hover fill and a filled pressed state.
- **UX2-02.** Inactive pills are outlined, and short titles are not padded to the minimum width.
- **UX2-06.** Command History is anchored to the terminal panel, and its width is capped to the panel.
- **UX2-16.** The rail shows only whole tiles, then a "+N" control (it opens the project switcher) that counts every
  other open project. The scroll view and its fade are gone.
- **UX2-15.** One dot glyph per state in the tile and in the rows (a ring on a selected switcher row). The badge
  positions on the avatar corner are unchanged: they are rail spec cutouts, and the hover hint explains them.
- **UX2-31.** Search Everywhere rows are at full contrast; only unavailable actions dim. System menu items (Writing
  Tools, Character Viewer) are not listed. A match with more than one run starting mid-word is dropped
  (`Limits.searchEverywhereMaxMidWordRuns`).
- **UX2-43.** During a merge, the branch popup shows the block reason above the rows (the "Merging" pill colours), and
  the rows dim to 0.4 with no hover.
- **UX2-55.** Go to Line past the end shows "past the end, Return goes to the last line" in `SunText`.
- **Deferred.** UX2-34 (Kite's own find bar is an editor feature). The Low items not done are listed with reasons in
  the report.
- **Harness, not app.** The English `TerminalErrors` strings in VI renders: CoreKit follows the process language, and
  the app ships vi.lproj. The project.yml "Binary file" banner came from the fixture's `.binary` default, now text.

## 2026-11-16 — UX1/UX2 review fixes (`docs/slp/reports/UX1-fixes.md` §7)
- **Disabled switches (B-m6).** A switch disabled by another setting shows off, with a visible neutral track, whatever
  value is stored. The stored value is kept and comes back when the row is enabled again. The disabled stepper row
  dims its value too.
- **Mark resolved (B-m7).** While conflict markers remain in the file on disk, Mark resolved (the header chip and the
  row action alike) asks "Mark resolved anyway?" instead of being disabled, so a file that really contains
  marker-like lines can still be marked.
- **Hidden projects never take the keyboard (A-M1/M2).** A card field, a queued tool-window move or ⌘T, and the
  terminal or list focus takers act only in the shown project. On return, an open card gets the keyboard back.
- **Get Info (A-M3).** The card closes when its project hides or when a card opens; Esc goes to the card.
- **Deferred:** A-m9 (pause hidden terminals' display links: measure two busy projects live first), B-m9 (sidebar
  rule from the terminal font setting), B-m12 (truncation reader cost: measure first), `HostingWindowFactory`
  teardown (it would drop closed test windows' controllers; it changes every hosted test, so it is left for a
  separate step).

## 2026-11-16 — Review C fixes (`docs/slp/reports/UX1-review-C.md`, report `UX1-fixes.md` §8)
- **Mark resolved reads conflicted files (CLAUDE.md §6).** To count the remaining markers, Mark resolved reads only a
  file that git lists as conflicted, only after an explicit click, and only after the unsaved-edits question. It never
  logs the contents. A conflicted `.env` is therefore read for the count, as the user asked to resolve that very file.
  No skip list.
- **Window teardown (C-m8).** The app's window teardown is not changed before the release. The as-shipped release of
  a closed window's root view stays a known issue in `ProjectWindowReleaseTests`; the controller-drop runs are
  diagnostics, named as such.
- **Card focus after a switch (C-M1).** Every card that `hasOpenCard` counts gets the keyboard back when its project
  is shown again. Find in Files' query field does it on unhide, like `FocusOnAppearTextField`.

## 2026-11-14 — Step 50: Settings → Terminal split into "Terminal" and "Shell" (Supervisor decision)
- **Decision:** Settings gets a new tab "Shell" next to "Terminal". "Terminal" keeps the looks: theme, font, cursor (step 50 W3), preview. "Shell" takes the behaviour: engine, Option as Meta, scrollback, scroll to bottom on input, ⇧↩ newline, new-tab folder, copy on select (step 50 W1). Existing Settings key names stay. The Shell tab has its own SF Symbol, EN and VI title, and a place in the Settings tab order.
- **Reason:** the user's 2026-11-09 criterion (the Terminal pane's last row is whole at Extra Large without scrolling) failed once the Cursor group was added: the last row ended at 914 pt and the pane shows 718 pt. The W1 rows would add about 150 pt more. Splitting keeps the criterion instead of relaxing it. Each tab has its own whole-last-row-at-Extra-Large test (en, vi).

## 2026-11-15 — Step 50: AI agent fidelity (Supervisor decisions on plan 50 §7.5)
- **Terminal identity.** Tabs get `TERM_PROGRAM=Kite` and `TERM_PROGRAM_VERSION` from `Bundle.main`; inherited
  terminal variables (`TERM_PROGRAM*`, `LC_TERMINAL*`, `ITERM_*`, `KITTY_*`, `WEZTERM_*` and similar) are stripped.
  Reason: Claude Code and Codex choose notification channels and key setups from these; Kite must never be taken for
  iTerm2 or kitty.
- **Progress.** OSC 9;4 drives Kite's own "working" mark on both engines; SwiftTerm's built-in progress bar is not
  shown. Reason: one look on both engines, one agent-state model for tabs, notifications and step 51.
- **Image paste.** With the foreground process `claude` or `codex`, ⌘V with only an image on the pasteboard sends ⌃V
  so the agent attaches the image; elsewhere a short hint. Settings switch, on by default.
- **Scrollback default.** 50,000 lines only if a measurement shows under about 50 MB extra per tab with a long Claude
  transcript on both engines; otherwise 20,000. Numbers recorded in the step 50 report.
- **New AI Session.** The sparkle is one click for the last-used agent; a chevron or right-click opens Claude Code,
  Codex, Custom; Settings sets the default.

## 2026-11-16 — Step 50 X1: kitty keyboard protocol stays off on SwiftTerm (Supervisor approved)
- **Decision:** `TerminalKittyKeyboardFilter` removes `CSI > n u`, `CSI < n u`, `CSI = n ; m u` and `CSI ? u` from
  program output before SwiftTerm parses it, so the protocol never turns on and programs detect it as unsupported.
  Both engines now send ⌃C as 0x03 and ⇧↩ as ESC CR (switch on) or CR (off).
- **Reason:** measured on SwiftTerm 1.19: with any flags pushed, ⌃C goes out as `CSI 99;5u`, which the pty line
  discipline does not turn into SIGINT; a cooked-mode child under a program that pushed flags could not be
  interrupted (`SwiftTermKittyInterruptTests`). SwiftTerm's CSI handlers are internal, so a feed filter is the only
  unpatched way.
- **Trade-off and planned fix:** Codex (crossterm) gets ESC CR for ⇧↩, read as Alt+Enter. If LC1 A-2 shows this does
  not insert a newline in Codex, ⇧↩ sends ⌃J (0x0A) in tabs whose foreground process is `codex`.
- **Keys:** no-⌘ main-menu keys other than ⌃Tab, ⌃⇧Tab, ⌃`, ⌃⇧` and ⌥F12 are withdrawn while a terminal has focus
  (`ShortcutContext.globalExceptTerminal`), so ⌃_ and the other agent keys reach the program.

## 2026-11-16 — Scrollback: SwiftTerm follows the Settings length, default 20,000 (Supervisor rule 2026-11-15)
- **Decision:** the Settings scrollback length (`terminal.scrollbackLines`, default now 20,000) applies to both engines;
  tabs of both engines follow a change while open (`TerminalScrollbackLength`; Kite: `KiteTerminalSession.followScrollback`,
  brief KE-C, 2026-11-20): a lower length drops the oldest lines at once, a higher one keeps every line.
- **Reason:** SwiftTerm kept its own 500 lines (step 50 X1b defect 1). Measured (X1b): SwiftTerm 70 MB per tab at 20,000
  lines and 171 MB at 50,000; Kite engine 14 / 21 MB. The 50,000 rule (under about 50 MB extra) fails, so 20,000.

## 2026-11-16 — Step 50 X3b: drop and paste of files, image paste, terminal identity (Peer choices)
- **Escaping.** Dropped and pasted paths are typed as Terminal and iTerm2 type them: a backslash before each ASCII
  character other than letters, digits and `/ . _ - + , : @ %`; non-ASCII as is (file URLs give decomposed, NFD,
  paths, typed unchanged); a path with a control character in single quotes. Reason: the familiar form, which Claude
  Code recognises for dropped images; a backslash-newline would join lines.
- **Precedence.** ⌘V takes file URLs before text (Finder's ⌘C adds the file name as text), text before an image. A
  drop takes file URLs, then text; text dragged from inside Kite counts only from a text view, so a project rail
  tile (private plain text) types nothing.
- **Switch off.** With "⌘V pastes images into AI agents" off, an image-only ⌘V does nothing (the old behaviour), no
  hint. A drop does not activate Kite; it only makes the terminal the window's first responder.
- **Strip list.** Besides the decided `TERM_PROGRAM*`, `LC_TERMINAL*`, `ITERM_*`, `KITTY_*`, `WEZTERM_*`, the list
  also removes `ALACRITTY_*`, `GHOSTTY_*`, `VSCODE_*`, `KONSOLE_*`, `ZELLIJ*`, `TERM_SESSION_ID`, `WT_SESSION`,
  `WT_PROFILE_ID`, `TERMINAL_EMULATOR`, `VTE_VERSION`, `COLORFGBG` (a wrong light/dark hint for the agents),
  `WINDOWID`, and `TMUX`, `TMUX_PANE`, `STY` (a Kite tab is not inside the multiplexer Kite was started from).
  `TERMINFO` is kept. Codex is detected by a `codex` path component (`TerminalForegroundActivity.includesCodex`).

## 2026-11-16 — Step 50 X4a: VS16 widens, Menlo in the symbol cascade, no colour emoji for one-cell symbols (Peer choices)
- **VS16 widens (supersedes ADR 0031 D4's "VS16 does not widen").** On the Kite engine U+FE0F after a one-cell
  scalar with the Emoji property makes it 2 cells (`UnicodeWidthTable.narrowEmoji`, generated from Unicode 15.0.0
  `emoji-data.txt`), only when the next column is on the row; at the last column it stays 1, as in SwiftTerm. VS15
  never changes a width. Reason: Ink's string-width and SwiftTerm count `☑️` as 2; box borders moved (FR-TERM-50).
- **Menlo second in the cascade** (`TerminalKitDefaults.monospacedSymbolFontName`, after the cell-fitted STIX entry,
  before Apple Symbols and Zapf Dingbats), both engines. Reason: Menlo's dingbats and `●` fit a terminal cell in every
  face; Zapf Dingbats' and Apple Symbols' are 1–2 pt wider (FR-TERM-51). Chosen over a scaled Zapf entry (smaller,
  lower glyphs) and per-glyph scaling (Kite engine only).
- **No colour emoji for a one-cell symbol (Kite engine).** When CoreText's fallback is a colour font and the scalar is
  one cell wide, the first non-colour font of the face's default cascade draws it (`⏺` from STIX Two Math). Wide
  emoji and VS16 clusters keep the emoji font.
- **Left as known issues (SwiftTerm, system font only):** italic dingbats and bold/italic `⎿`; SwiftTerm's
  `FontSet.init` (`MacTerminalView.swift`, v1.19.0) derives those faces with `NSFontManager.convert`, which drops the
  cascade, and the faces cannot be set from outside without patching SwiftTerm.

## 2026-11-16 — Step 50 X5/X6: Lead decisions
- **Agent chevron hides while the tab strip overflows** (x5a blocker, option b). Reason: with the 14 pt chevron the
  minimum window showed one whole pill instead of two (user criterion kept); right-click on the sparkle still opens
  the agent menu.
- **Fit-to-title pills keep a fixed overflow viewport.** At some scroll positions a gap of up to one pill shows
  before »N. Reason: the alternative (viewport sized to the shown pills) moves »N, "+", the sparkle and Maximize
  whenever the scroll position changes; moving targets are interaction defects (UX1).
- **SwiftTerm OSC parser defect kept as a known issue:** an OSC 9 / 777 text whose bytes include 0x80–0x9F at a PTY
  read boundary (U+202E, some Vietnamese letters) ends the OSC early and the signal is lost. Fixing it needs a
  SwiftTerm patch or a Kite-side pre-parser for OSC 9 / 777 (candidate, like the kitty keyboard filter).

## 2026-11-16 — RV1: verification that judges (Lead decisions)
- **Layout audit from two trees.** AppKit views plus the in-process accessibility tree of SwiftUI hosting views.
  SwiftUI builds that tree only after `AXEnhancedUserInterface` is set on the test process's own `NSApplication`
  (`LayoutElementCollector.enableAccessibility`); nothing outside the process changes (no preference, no TCC, no AX
  client). Reason: SwiftUI `Text` has no `NSView`; the view tree alone sees almost no label.
- **Checks are conservative lower bounds.** SwiftUI truncation is judged by the label's width in the regular system
  font at the size the frame's line height implies; contrast takes the colour covering ≥ 2 % of the frame with the
  largest ratio. A miss is possible, a false alarm is rare. Thresholds live in `LayoutAuditLimits`; accepted findings
  in `LayoutAuditException.all`, each with a reason, reviewed by the user.
- **Audit in `make test`.** Snapshot suites run in audit mode without `KITE_SNAPSHOT_DIR` (reduced matrix, no PNG);
  `KITE_LAYOUT_AUDIT=0` is a local escape hatch, never used in a gate.
- **Reduced matrix by default.** Of the axes a test varies (appearance, text size, locale, theme), the all-normal and
  the all-worst combinations; states (shots, narrow, sidebar) all stay. `KITE_RENDER_FULL=1` renders everything.
- **Targeted renders follow changed lines (P2).** `render-suites` maps changed lines to the members they are in and
  closes over references; the brief's whole-type graph stays as `--coarse`. Unit-test files are not render input.
  Non-Swift render inputs select every suite. Reason: almost every UI change touches a shared constants file, which at
  type level selects every suite.
- **Clustering (P2).** Single linkage within one image size: boxes with IoU ≥ 0.5, or the same screen family with a
  gap ≤ 3 % of the longer side. An image near a same-family change is clustered, not an outlier.
- **Interaction defects stay in LC1** (`scripts/live-check/`); renders cannot show them.
- **Snapshot-fixture windows drop their content controller after close (P3).** Only for windows opened while a test
  declared under `AppTests/Snapshots/` runs; every other test keeps the shipped teardown that
  `ProjectWindowReleaseTests` documents (UX1 review C m8). Reason: hosting every fixture in one `make test` process
  ran AttributeGraph out of data space (`GitCommitSnapshotTests`), as in the step 50 renders.
- **`SidebarSelectionStateTests`' opt-in probe stays render-only** (`isRendering`). Reason: in audit mode it would
  activate the app and steal focus in every `make test`.
- **Always-full suites:** `TextSizeSnapshotTests`, `ThemesOverviewSnapshotTests`, `SettingsSnapshotTests`
  (`RenderMatrix.alwaysFullSuites`), in renders only.
- **`make test` audits the worst variant only** (dark, Vietnamese, Extra Large, Kite Sky); renders audit everything
  they render (normal and worst by default). Reason: auditing both in `make test` doubled it (16 → 32 min); the
  normal variant of changed screens is audited by the gate's targeted render.
- **False alarms fixed at their cause (P4), each with a test:** a control wholly inside a sibling at least 4× its
  area is nested (pill close button), and a SwiftUI button and the unlabelled AppKit button that draws it are one
  control. Elements outside the visible rect of their scrolling ancestors are not judged (lazy rows). Text fields may
  reach 2 pt (their alignment insets) past their slot. SwiftUI text is measured in Kite's text-style fonts first.
  Contrast skips text that something drawn above it covers (scrim, popup card, judged from pixels), and never takes
  a highlight band or a binning split of the background as the text colour. P1's planted-defect tests pass unchanged.
- **Accepted findings (user review):** `LayoutAuditException+RV1Reasons.swift`, 4 groups (A1–A4), each measured on its
  render. A1 (the expanded rail row in the Floating Glass rows sheet tail-truncates a long branch line; the popover
  shows it whole) is a Lead design call.
- **Known flake, not RV1:** `RestoredScrollbackFeedTimingTests.kiteFeedsTheLargestRestoreWithinTheBudget`
  (TerminalKit) failed once at 0.0503 s against its stall budget under load; it passed in the other runs.

## 2026-11-18 — Step 52: Coordinator ("Agent tổng") (PO plan stateful-beaming-tulip, Lead decisions)
- **Agent tổng is an ordinary Claude Code session that Kite starts in a terminal tab.** There is no SDK, no API key
  and no new dependency, and Kite makes no network call. Cross-session messages (`ListAgents`/`SendMessage`) are Claude
  Code's own. Hub step A (Hub repo `docs/REPORT-A.md`) proved the round trip between local sessions.
- **Typed lines.** Coordinator: `claude --name agent-tong --add-dir <project>…`, one `--add-dir` per project on the rail
  at launch, the hub itself left out. `--add-dir` lets agent tổng Read each `docs/slp/STATUS.md` without a permission
  prompt (REPORT-A finding 3). New AI Session with Claude Code: `claude --name <project folder name>`, so agent tổng
  finds each Supervisor by the session names in `projects.md`. There is a Settings switch, on by default. Codex and
  Custom are never named.
- **Folder names reach the typed line now.** This is an exception to brief 40 "Safety". It stays safe because each
  word goes through `ShellWord`: a word of safe ASCII characters is typed as is; any other word is single-quoted, with
  `'\''` for each `'`, which reads the same in zsh, bash and fish. A name loses its control characters and leading `-`.
  A path with a control character is skipped.
- **Name rule for a second tab:** `Name-2`, `Name-3`… (the lowest number no live tab of the same workspace has).
  The names are not persisted. Two projects whose folders have the same name get the same name; the hub skill then
  tells them apart by `[ref]`/cwd.
- **The coordinator flow never touches the user's agent choice.** It opens a tab through the same steps as New AI
  Session: hold the command, check the tool, then type (`runAISession`). A live tab tagged `agent-tong` in the hub
  workspace is selected instead of opening a new one.
- **Shortcut ⌃⌥⌘A, the same in both presets.** Tests show it is free in both presets and not reserved.
- **First use:** the folder picker; then, for a folder without `CLAUDE.md`, a confirm dialog and a create-only write
  of the hub template. The template is the Hub repo's files, shipped in `App/Resources/HubTemplate`, with a generic
  `projects.md`.
- **Hub `.claude/settings.json` denies Bash.** It lives in the Hub repo and the template, not in Kite's or the user's
  settings. Reason: shell calls with operators stopped agent tổng at a permission prompt (REPORT-A finding 3), and it
  only needs Read and the messaging tools.
- **Settings → General:** the "AI Session" and "AI agents" groups are merged into one "AI agents" / "Agent AI" group.

## 2026-11-19 — `make release-build` uses the last released build number (Supervisor)
- **`make release-build` builds with project.yml's `CURRENT_PROJECT_VERSION` as is (`build-number.py current`) and
  never writes project.yml; only `make release` (scripts/dist.sh dist) takes the next number and writes it.** Reason:
  release-build used to build with the number + 1 and leave the file unchanged, so the installed 0.1.0 had build 3 and
  the next release, 0.1.1, was published as build 3 too; Sparkle compares `CFBundleVersion`, saw nothing newer and
  offered no update. A local build now always carries the last released number, so every release is newer.
  release-build also reads `PRODUCT_BUNDLE_IDENTIFIER` and `MARKETING_VERSION` with scripts/project-setting.sh (the
  Release value) instead of the first line of the key.

## 2026-11-19 — `make release` can republish the latest version with a higher build (Supervisor, PO request)
- **Entering the latest released version in `make release` republishes it instead of being refused.** It prints
  "v<x.y.z> is already released (build <n>)" and asks `Republish v<x.y.z> (build <n>) as build <m>? [y/N]` (default
  No). The build is project.yml + 1 as always. It must be greater than every build in the feed: release.sh checks the
  local feed, and dist.sh checks the fetched feed before it builds. A version lower than the latest release is now
  refused at the prompt. Reason: 0.1.1 was published as build 3, the same build as the installed 0.1.0, so Sparkle
  offered nothing. 0.1.1 has to ship again as build 4 without a new marketing version.
- **A republish keeps the release and its tag.** `scripts/dist.sh dist <v> --republish` builds, signs, notarizes and
  zips exactly as a release does, then runs `gh release upload v<v> <zip> --clobber` (no `release create`, no tag
  change). It replaces the feed item of that version in place (`dist-tool.py appcast-add --replace`: new
  sparkle:version, length, edSignature and pubDate; the other items are kept) and pushes the feed, then updates the
  release notes. Only the latest version in the feed can be republished. release.sh commits project.yml as
  `chore(release): Kite <v> (build <m>, republish)`. Reason: the download URL in the feed stays the same, and no
  tag is ever rewritten.

## 2026-11-19 — Coordinator: a project folder is never taken for the hub (Supervisor design choice)
- **A folder is the coordinator hub only when it has `.claude/skills/agent-tong/SKILL.md` (the template's skill,
  `CoordinatorHubFolderState.markerPath`). A folder with neither the marker nor `CLAUDE.md` may become the hub (the
  existing confirm-and-write flow). A folder with its own `CLAUDE.md` and no marker is a project:** Kite shows "“…”
  looks like a project, not the coordinator hub" with Choose Another Folder… (default) and Cancel, and never writes
  into it, stores it or starts the coordinator there. The check runs on the first-use pick, on the stored folder at
  each Window → Coordinator (a stored project is forgotten) and on Settings → General → Choose…. The panel says "not a
  project folder" and opens in the folder holding the current window's active project. Reason: the PO picked their
  project folder on first use; Kite saw its `CLAUDE.md`, took it as set up and started `agent-tong` there without the
  coordinator skill, with no warning.

## 2026-11-19 — Settings: the tab bar sits below the title bar (PO report on 0.1.1)
- **The Settings tab chips are a 52 pt row right below the 32 pt title bar, no longer in it beside the traffic
  lights.** Only the glass shell runs under the transparent title bar. The window grows by the title bar (32 pt:
  572 / 632 / 722 / 826 for Small … Extra Large, `settingsWindowHeight(at:)`), so the content below it keeps the old
  window heights (`settingsContentHeight`) and the pane keeps its size. Reason: on macOS 27
  the title bar draws over content placed under it; the PO saw the glyphs hidden at the traffic lights' height and
  the selected chip only around the label. `SettingsWindowTitlebarTests` checks the app's own Settings window.

## 2026-11-19 — Maximize Terminal keeps the project rail (MAX-rail, PO option A; Peer design choices)
- **Maximized, the window keeps its rail column, drawn collapsed (icons) whatever the rail's width was.** The
  override is per window (`\.projectRailForcesCollapsed`, set by `ProjectRailSidebar` while the terminal is
  maximized); the app-wide `projectRailIsExpanded` setting is never written, so restoring brings the rail back as it
  was and other windows keep theirs. The footer's Expand / Collapse Rail button is left out while forced collapsed
  (it would do nothing visible in this window). The terminal panel is placed as the main panel is with the sidebar
  hidden (`SidebarHiddenMainLayout`): after the traffic lights, its header at their height, down to the bottom.
- **The maximized header's bell button (`TerminalBellJump`) is shown only in a window without a rail**
  (`TerminalBellJump.shown`). Reason: the rail is visible now and its tile already shows the bell badge; two marks
  for one bell would compete, and the rail's tile is the place every other bell shows. Project windows always have a
  rail today, so the button is a fallback only.
- **Switching project while maximized: each project keeps its own layout.** The project switched to opens as it was
  (normal unless it was itself maximized); switching back finds the first one still maximized. Reason: Maximize
  Terminal is already per project (`terminalMaximizedProjects`); carrying it over would change and persist another
  project's layout without the user asking, and one ⇧⌘↩ there gives the same result.

## 2026-11-19 — Settings: the tab bar takes the default focus; the title bar stays transparent on every showing (ST2, Peer design choice)
- **The Settings tab bar is one keyboard stop and the window's default focus.** Root cause: SwiftUI gives a window's
  default focus to its first focusable view, which was General's "Show hidden files" switch; its `@FocusState` ring
  (`SettingsFocusRing`) then showed as soon as Settings opened. The tab bar is now focusable (no focus effect) and comes
  first, so it takes that focus and no control draws a ring at open. The arrow keys move the tab selection there (the
  selected chip shows it, so the bar is not a dead stop and needs no ring); Search Everywhere's navigation still focuses
  a control with its ring. Chosen over making the window itself first responder: with that, Tab did not move into the
  pane in the hosted tests. Tab traversal into the pane follows the system's Keyboard navigation setting, as before.
- **`WindowChromeView` re-applies the chrome when `titlebarAppearsTransparent` is turned off.** Root cause: SwiftUI
  reuses the Settings window and, when it shows it again, turns `titlebarAppearsTransparent` back off; no new move to a
  window or layout pass followed, so the title bar drew its own background (`NSTitlebarBackgroundView`), a lighter
  band over the shell in light mode (#F9FBFE over #D8EAFA). The view now observes that property as it already did
  `titleVisibility`. `SettingsWindowTitlebarTests` checks the band against the tab row (sRGB window, light and dark).

## 2026-11-19 — Coordinator follow-ups (HUB-C, step 52 known limits; Peer design choices)
- **Two open projects whose folders share a name get `<folder>@<parent>` session names** ("Kite@work",
  "Kite@me"), with more ancestors (`Kite@src@a`) while the parents match too; a folder whose name no other open
  project has keeps its plain name. Both projects of a pair get the suffix, so the names differ whichever opened first.
  Pure: `ClaudeSessionName.base(project:among:)`, over the rail's projects at each New AI Session. Reason: `@` needs
  no quoting in any shell, reads as "Kite at work", and cannot be mistaken for the `-2` numbering.
- **The Claude Code session name is part of the remembered terminal tab** (`TerminalTabRecord.claudeSessionName`,
  record version 3; versions 1 and 2 still restore, without names). A restored hub tab is the coordinator's again and
  Supervisor numbering goes on. The restored tab is still a fresh shell: nothing runs until the user asks.
- **Coordinator types its line again in its tab when that tab's shell is idle** (its `claude` quit, or a restored
  tab), checked by the foreground probe Kite already has, right before typing. Nothing is typed while another program
  runs there, or while the tab's own start may still be on its way: from an AI session's start until the probe first
  sees an agent in the tab (`TerminalTab.isAwaitingAgent`). Reason: never type into another program; a second press
  right after the first must not type the line twice.
- **A stored hub folder that fails to open is kept** (the error is shown). Reason: a volume that is not mounted is
  often away only for now; Settings → General changes or clears the folder. A folder that turns out to be a project
  is still forgotten.

## 2026-11-19 — Terminal selection while a program redraws (SEL1, SwiftTerm engine; Peer design choices)
- **Fixed in the SwiftTerm engine**, the default (`AppSettings.terminalEngine` = `.swiftTerm`); the Kite engine is
  not changed (its gaps are in `docs/slp/reports/SEL1.md`). SwiftTerm stays pinned and unpatched.
- **A selection survives output; it is cleared only when its own text changes** (iTerm2's rule). SwiftTerm v1.19.0
  cleared it before every chunk of output and on every line feed while mouse reporting was allowed, so each Claude
  Code spinner tick dropped it. Kite parses output with reporting not allowed and checks the selection 30 ms later
  (`TerminalKitTiming.selectionOutputCheckDelay`, so a frame split over two reads is judged whole; deferred while
  synchronized output is on): kept while its text is unchanged; moved up with its lines when a full scrollback drops
  lines; cleared when its text changed, its first line left the buffer, or the screen switched.
- **With mouse tracking on, a plain drag goes to the program; Option-drag and Shift-drag select in Kite.** Reason:
  that is iTerm2's behaviour (Option bypasses mouse reporting; Terminal.app's modifier was not checked here), and
  Claude Code's fullscreen renderer (the one that turns tracking
  on: 1000 + 1002 + 1003 + 1006, read from the local 2.1.311 binary's strings) has its own selection with copy on
  select through `pbcopy`, which a Kite-side drag would break. Shift was already SwiftTerm's bypass (unless the
  program asked for Shift, XTSHIFTESCAPE); Option is new.
- **A drag starts at the press's cell**, not at the first drag event (SwiftTerm's anchor), so a fast drag does not
  lose its first characters.

## 2026-11-19 — Kite engine selection over redraws and mouse tracking (KE-A + fix round 1; Lead decisions)
- **The Kite engine keeps a selection by the SEL1 rule**: kept while its selected text is unchanged, compared with
  text read in the same lock hold as the frame it judges (never a screen the feed thread has moved on from). A
  screen copied while synchronized output (2026) is set is half drawn, so it is never compared: the next frame
  without 2026 does the check. Other text clears the selection only when it still differs at least
  `TerminalKitTiming.selectionOutputCheckDelay` later (next frame or a one-shot timer), so a frame split over two
  reads is judged whole; a resize, a main ↔ alternate switch or the first line leaving the buffer clears at once.
  Reason: parity with SEL1 on the SwiftTerm engine; Claude Code redraws its live region on every spinner tick.
- **Option bypasses mouse tracking on the Kite engine as Shift does; under tracking an Option-drag selects linear
  text**, without tracking it stays rectangular (T11). Reason: same bypass as the SwiftTerm engine (SEL1) and
  iTerm2; Option cannot mean both "bypass" and "rectangle" under tracking.
- **A release that finds changed text puts off copy on select**: the copy runs when a later check keeps the
  selection, and nothing is copied when it is cleared. Reason: copying at once could copy a half-drawn frame;
  dropping the copy would lose a selection that survives the split frame.

## 2026-11-20 — Kite engine emoji clusters and reflow at the cap (KE-C; Lead decisions)
- **A skin tone (U+1F3FB–1F3FF, `Emoji_Modifier`) joins the cell before it when that cell's last scalar is an
  `Emoji_Modifier_Base`** (also inside a ZWJ sequence); after a one-cell base (`☝🏽`) it widens the cell to 2 under the
  VS16 conditions. Otherwise it takes a 2-column cell of its own (`a🏽` = 1 + 2). **A regional indicator joins a cell
  that holds exactly one regional indicator**, so a pair is one 2-column flag and a lone one stays 2 columns. Keycaps,
  ZWJ, VS16 and combining marks are unchanged. Reason: Ink's string-width, which Claude Code and Codex use to lay out
  their boxes, counts each of these as 2 columns. SwiftTerm 1.19 differs on `☝🏽` (1 column) and `a🏽` (joins); the
  Kite engine follows string-width there (`EmojiClusterParityTests`). Data from the committed `emoji-data.txt` only.
- **Reflow at the scrollback cap is unchanged**: both engines cap physical rows and give identical lines on the same
  bytes (120 → 80 → 120, `ReflowCapParityTests`); narrowing drops the oldest logical lines, widening does not bring them
  back. T17's "10 000 → 6 652" counted physical rows and is no loss against SwiftTerm.

## 2026-11-20 — Kite engine memory on the fullscreen stream (KE-E; Lead decisions)
- **The KE-D fullscreen memory row (Kite 10.0 vs SwiftTerm 2.2 MiB) is judged a harness artefact, not a gap.** A
  per-region split (`TermPerfRegions`) shows the Kite difference is the one viewport-sized bitmap store that a direct
  `draw(_:)` keeps for `shiftUp`, while SwiftTerm's layer in a deferred, never-shown window gets no contents at all.
  Through AppKit's real display cycle (`defer: false` window, never shown) the view costs Kite 11.2 MiB and SwiftTerm
  22.7 MiB fullscreen (15.1 vs 48.6 MiB classic; SwiftTerm's layer takes an 18.8 MiB RGBAh IOSurface). The audit row
  uses the real-cycle numbers. Reason: measured, both engines in the same window and cycle.
- **`updateLayer()` drops a bitmap store left by an earlier direct `draw(_:)`** (`dropBitmapStore()`); the next such
  draw makes a new one and draws it in full. Reason: the layer shows its own surface, so the bitmap store was a second
  9 MiB copy for the life of the window. How often the app reaches that path is not measured (`cacheDisplay` does not).
- **The `draw(_:)`-path store stays.** Reason: it is what makes scrolling by `shiftUp` cheap on that path; it is not
  held alongside the layer surface any more.

## 2026-11-20 — Run and problems placement and run flow (S47; Supervisor decisions on the Lead's plan)
- **No new package.** Task detection (pure Makefile, `package.json` and `Package.swift` parsers, file reads only) lives
  in FileSystemKit, the pure compiler-output problem parser in ProcessKit, models and protocols in CoreKit. Reason:
  CLAUDE.md §2 fixes the kit list; both fit existing kits' roles.
- **Without active shell integration the Problems list offers "Read Output"**, which parses the run tab's scrollback
  on request. Reason: automatic problems need the command-end mark (zsh integration only); a manual path keeps other
  shells usable.
- **Run Again reuses the run tab while its shell is idle**, else opens a new tab. Reason: no tab pile-up per rerun.
- **PO-approved: a third sidebar segment "Run"** (Tasks above, Problems for the last run below). It is on View > Tool
  Windows > Run, ⌘4 in both presets. This changes the approved two-chip Floating Glass navigator. Reason: one
  persistent place for tasks and the problems of the last run, next to Files and Changes. The full render matrix
  runs once at the end of S47 because shared chrome changes.

## 2026-11-20 — Run segment details (S47 Peer 2, [design choice]; the Lead confirms or changes them)
- **A file event "names a manifest" by stamps.** The watcher's events name folders, not files, so `RunManifestProbe`
  compares the modification date and size of the manifest names in the event's folders (root names in the root,
  `Package.swift` down to the locator's depth) with those taken at the last detection, after a 500 ms debounce.
  Reason: an edit to `README.md` or a source file never re-reads the manifests; an added, edited or removed manifest
  does. The names come from FileSystemKit's parsers, so the two lists cannot drift.
- **A nested Swift package's tasks keep the detector's names** (`build (Packages/Core)`, `test (Packages/Core)`) in
  the one Swift group; the run tab is named the same. Reason: the ids stay unique and the row says which package.
- **A shell still `.waiting` 3 s after its tab opened counts as "no shell integration"** (Read Output offered); a
  later `.active` hides the note again. Reason: zsh marks its first prompt well within that; a broken setup never does.
- **A single click on a problem row opens it** (as a Find in Files result does); a task row needs a double click,
  Return or its Run button, so a click never starts a process.

## 2026-11-20 — Sidebar navigator with three chips (S47; PO-approved design and test change)
- **PO-approved: in the compact navigator row the chips that are not selected show only their glyph and badge.**
  Their label stays in the help tag and in VoiceOver. The selected chip keeps its glyph and label. The regular row
  stays wherever it fits. Reason: measured with `SidebarNavigatorFitTests`, three labelled chips need 273 pt at
  Medium, while the sidebar is 260 pt by default and 220 pt at its minimum. The regular row does not fit at any text
  size.
- **PO-approved test change:** `mediumKeepsTheRegularRow` becomes "Medium keeps the regular row at the widest
  sidebar, otherwise the compact row; every chip stays whole". `chipsFitTheSidebar` is unchanged. The full render
  matrix of S47 checks the navigator at every text size, in EN and VI, light and dark.

## 2026-11-20 — Menu bar AI sessions (step 51; Supervisor decisions on the Lead's plan)
- **`NSStatusItem` + transient `NSPopover` hosting SwiftUI**, owned by the composition root. Reason: the popover follows
  Kite's text sizes and can be rendered; an `NSMenu` cannot, and `MenuBarExtra` is not owned by the composition root.
- **Icon: three template images** (idle, working, needs you; needs you wins, then working). No count beside the icon;
  VoiceOver label carries the counts. Reason: a glance is enough, the menu bar stays narrow.
- **Rows only for tabs running an agent now**, grouped by project in rail order; an exited agent drops off at the next
  poll round. A bell mark on an agent tab reads "Needs you". Reason: Kite keeps no session history beyond the tab.
- **Row time = how long the current state has lasted** (before any change: since the agent was first seen).
- **Strings in a new `MenuBar.xcstrings`.** Reason: keeps the shared `Localizable.xcstrings` out of this step.
- **Focus:** opening the popover does not activate Kite or steal focus from the front app; Esc or a click outside
  closes it and focus stays where it was; one click on a row activates Kite with that project and tab. Settings →
  General → "Show AI sessions in the menu bar", default on.

## 2026-11-20 — Menu bar panel: a non-activating panel, not an `NSPopover` (step 51 P2; for the Lead's approval)
- **Decision:** the status item opens a borderless **non-activating `NSPanel`** (`MenuBarSessionsPanel`) under the
  icon, with the popover card's look drawn by SwiftUI, instead of a transient `NSPopover`. Everything else of the
  Supervisor decision stands (status item owned by the composition root, SwiftUI content with Kite's text sizes,
  renderable).
- **Reason:** the binding focus rules. A popover's window can take the keyboard only while Kite is active: without
  activating Kite, Esc never reaches it, and a click in another app does not close a transient popover (the same
  finding as `ClickPanelPresenter`: "an `NSPopover` took key, and the next click outside it only closed it"). A
  non-activating panel becomes key without activating Kite: the front app stays active with its menu bar, Esc closes
  the panel, a click in another app (global mouse-down monitor, no permission needed) or in a Kite window (the panel
  resigns key) closes it, and the front app gets the keyboard back on close.
- **Trade-off:** no popover arrow; the card sits 4 pt under the menu bar, centred on the icon and kept inside the
  screen.
## 2026-11-20 — Kite terminal beyond parity, first batch (KX; Supervisor decisions)
- **Scrollback keys**: ⌘PgUp/⌘PgDn page the scrollback, ⌘Home/⌘End go to the top / back to live, in
  `ShortcutRegistry` for both keymap presets. The SwiftTerm engine wires them only through SwiftTerm's public API from
  TerminalKit (no patch to the package); if that API cannot do it, the menu items and shortcuts are disabled on
  SwiftTerm tabs, never a silent no-op. Reason: PgUp/PgDn/Home/End go to the program, so no key paged the scrollback
  (KX survey #1).
- **"New output below" pill** while the viewport is scrolled up, after the keys: semantic colours, light and dark,
  EN/VI; clicking it returns to live. Reason: streaming agent output arrives unseen while the user reads above.
  Built in KX-05 as FR-TERM-87.
- **DEC mode 2031 / `CSI ? 996 n` colour-scheme reports** on the Kite engine. Reason: agents that pick a palette at
  start are told when macOS appearance changes (KX survey #5).
- **Codex ⇧↩ as ⌃J waits** for LC1 A-2, which runs only after the PO says go. `codex` is on this machine's PATH (read-only `command -v` check).
- **Deferred:** turn marks inside an agent session (next batch candidate), Kitty keyboard protocol (Q4 stands),
  ⌥-click cursor move, an OSC 52 write setting.

## 2026-11-20 — Single-file open (SFO; Supervisor decisions)
- **File > Open File… is ⌥⌘O in both keymap presets**; ⌘O stays Open Folder. Reason: ⇧⌘O is JetBrains Go to File;
  ⌥⌘O is free in both presets and not reserved by the system.
- **With no project window on screen, a file opens its parent folder as a project, then the file in a tab — except
  when that folder is the home folder, a volume root or `/`**: then the open is refused with a Welcome banner message.
  Reason: those folders are too broad for a project, and Kite has no project-less window.
- **Several files at once open in turn; the last one is active.** Reason: matches one-by-one opening.
- **A file outside every open project is a normal tab of the current window's active project** (restored with it);
  it gets no live FSEvents watching and is checked against the disk on tab and app activation. Reason: no new watcher
  per file; the existing checks already cover the common case.
- **Files are a `CFBundleDocumentTypes` entry `public.data`, role Editor, `LSHandlerRank` None.** Reason: Dock drops
  and `open -a` work, and Kite never becomes the default app for any file type.

## 2026-11-21 — Clean gate on a self-hosted runner (CI1, CI2; Supervisor, PO-approved 2026-11-20)
- **The clean gate runs in GitHub Actions on the PO's self-hosted macOS runner** (`.github/workflows/gate.yml`,
  `runs-on: [self-hosted, macOS, ARM64]`, the runner is registered to this repository only), triggered by a push to
  `gate/**` or `workflow_dispatch`. Agents push `gate/*` branches only (`scripts/gate-remote.sh`), never main, never
  force, and read the result with `gh`. Reason: this Mac's sandbox cannot fetch dependencies over SSH, and one shared
  runner serializes heavy gates (`concurrency: gate`) instead of the local heavy lock.
- **No secrets, no `pull_request_target`, `contents: read`, only `actions/checkout` and `actions/upload-artifact`,
  pinned to full commit SHAs** (v7.0.1, v7.0.2); checkout persists no credentials. Reason: the runner is the PO's
  machine; nothing a branch contains may reach a token.
- **The runner runs the same macOS and Xcode as the dev Mac** (macOS 27.2.1, Xcode 27.2, since 2026-11-21). The
  macOS 26 / Xcode 26 workarounds of the first CI branch (Swift 6.3 call-site fixes, the split menu commands, the
  Xcode 26 AppIntents warning wording, `--build-system swiftbuild`, warnings as errors only from Swift 6.4) are not
  taken over. Reason: they only served the older toolchain; main passes the full gate on Xcode 27.2 without them.
- **The workflow picks the newest Xcode ≥ 27 through `DEVELOPER_DIR`, installs only a missing Metal Toolchain,
  swiftformat or xcodegen, and runs `make` in a new session without a controlling terminal.** Reason: never
  `xcode-select -s` or sudo on the PO's machine; Xcode ships the Metal Toolchain as a separate component (SwiftTerm's
  `Shaders.metal` needs it); a runner started from a Terminal window stops `zsh -l -i` children with SIGTTOU/SIGTTIN,
  which timed out the real-shell tests (CI1 report).
- **The local gate stays as the fallback when the runner is offline.** A warning or failure that differs between the
  runner and this Mac is reported, not allowlisted, without a Supervisor decision.

## 2026-11-21 — Timing-budget tests are skipped on the gate runner only (CI2; PO-approved exception)
- **The gate workflow sets `KITE_SKIP_TIMING_BUDGET_TESTS=1`** (and `TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS=1`
  for the app tests), so the tests that assert a wall-clock budget are skipped there. PO 2026-11-21: the runner skips the timing tests. Reason: the runner is a slower MacBook Air. `RestoredScrollbackFeedTimingTests` took 66 ms against its
  50 ms budget there (run 44845735102), and 79 ms in CI1.
- **No budget changes. The local gate on this Mac still runs every timing test at its original budget before every
  merge.** The switch is unset by default, so `make test` runs them all.
- **The skipped set is explicit.** Each such test carries `.tags(.timingBudget), .runsTimingBudget` (a
  `TimingBudget.swift` in each test target that has them).
  - `scripts/check-timing-budget-tags.sh` runs in `make test` through `make test-ci-scripts`. It fails when a test
    file measures elapsed time but has neither the traits nor a reviewed line in `scripts/timing-budget-exempt.txt`.
    This way a new timing test cannot fail the runner or escape the local gate unseen.
  - Opt-in perf and fuzz suites (`KITE_PERF_TESTS`, `LongFuzzConfiguration`) never run in `make test` and are not
    scanned.
  - The workflow log prints how many tests were skipped.

## 2026-11-21 — The gate is build + test; the rest is report-only (CI2; PO decision)
- **PO decision, 2026-11-21: the gate is build and test only.** `scripts/gate.sh` is the one gate, both on this Mac and on the runner
  (`.github/workflows/gate.yml` calls it). Its exit status is the result of `make generate build test` alone, run
  with these settings:
  - the timing-budget tests are skipped (`KITE_SKIP_TIMING_BUDGET_TESTS`);
  - `CHECK_WARNINGS=true` turns off the per-log warning checks;
  - `PIN_PREREQ=resolve-pins` turns off the pin checks, while the resolve still runs.

  The compiler settings stay the project's own, so compiler warnings are still errors.
- **Report-only:** these always run after the blocking step and never change the exit status:
  - the timing-budget tests at full budgets. A failing test is rerun alone once, and both results are reported. This
    replaces the line "the local gate still runs them at full budgets before every merge" in the entry above: a timing
    failure is now reported, not blocking, on both machines.
  - `make lint`;
  - `make verify-pins`;
  - `scripts/check-warnings.sh`.

  A summary block at the end of the log (and in `build/gate-summary.txt`) gives one line per step: BLOCKING or REPORT,
  name, exit status, short reason.
- **Reported problems are still fixed:** an unapproved warning, a lint finding or a pin mismatch in the summary is
  fixed as before. It just no longer fails the gate on its own.
- **Makefile:** a new `resolve-pins` target holds the resolve. `verify-pins` depends on it, and `build` and `test`
  depend on `$(PIN_PREREQ)` (default `verify-pins`). Reason: the gate needs the resolve without the checks. Plain
  `make build` and `make test` behave as before.

## 2026-11-21 — Secure input at password prompts (KX-SKE; Supervisor decision)
- **While the focused terminal is at a password prompt, Kite turns on macOS Secure Event Input** (as Terminal.app's
  Secure Keyboard Entry), and the tab's pill shows a lock. A password prompt is the pty's termios with `ECHO` off and
  `ICANON` on, read with `tcgetattr` on the master (both engines). Reason: KX-PW showed the Kite engine sends the
  right bytes; an event-tap typing tool (OpenKey, Vietnamese Telex) changed the PO's typed passphrase unseen.
- **Setting:** Settings → Shell → "Secure input at password prompts", on by default (`terminal.secureInputAtPasswordPrompts`).
- **One owner** (`TerminalSecureInputCoordinator`) makes the counted, process-wide calls only on a change. It is on
  only while the requesting terminal is in the key window of the active app. Under tests and renders the composition
  root uses an inert controller.
- **The pty is read only for the focused tab**, after its output or typing (40 ms) and every 500 ms while at a prompt.
  It is not read on a timer otherwise. Trade-off: turning the setting on while a prompt is already waiting takes
  effect after the next key or output.

## 2026-11-21 — Menu bar reads AI session files, read-only (S52 D1)
- **Who:** Supervisor (approved the Lead's plan on the PO's request); ADR form by Lead S52-2, 2026-11-24.
- **Context:** PO, 2026-11-21: the menu bar lacks a lot of information, such as how much context has been used. Context used, model and the real state
  (working / waiting for you / idle / error) exist only in the AI tool's own local files; FR-TERM-84 said no file of
  the AI tool is read. Research: `docs/slp/reports/S52-plan.md`.
- **Decision (local files only, no network, read-only, off the main thread):**
  - Claude Code, config dir `CLAUDE_CONFIG_DIR` else `~/.claude` (resolved at runtime): `sessions/<pid>.json`, the
    fields `sessionId cwd startedAt status waitingFor statusUpdatedAt` only;
  - the session transcript `projects/<encoded cwd>/<sessionId>.jsonl`, the tail only (capped by `Limits`), per line only
    `type subtype isSidechain timestamp message.model message.stop_reason message.usage.* isApiErrorMessage` and a
    tool_use block's `name`;
  - `cache/model-catalog/*.json`, `max_input_tokens` per model id (unknown model → tokens without a percentage);
  - Codex, `CODEX_HOME` else `~/.codex`: rollout tail, `token_count.info`, `turn_context.model`, `session_meta.cwd`,
    event types.
  **Never read:** message text, prompts, tool inputs and results, `.key` files, `last-prompt`, `file-history-*`,
  api-request blobs, `auth.json`, env, subagent transcripts. **Never logged:** any value read (counts and errors only).
  **Never written:** anything under those directories. A guard test checks the decoder has no content fields.
  Context window: from the catalog, never guessed.
- **Alternatives considered:** (a) keep FR-TERM-84 as it was and infer state from OSC 9;4, title glyph and output only:
  no context or model, and the PO's "Idle on a busy row" stays possible; (b) read the whole transcript: files reach
  313 MB, too slow and reads content; (c) a hardcoded model → window table: goes stale, guesses.
- **Consequences:** CLAUDE.md §6's "no reading outside what the user opens" gains this listed exception; the rows show
  context, model and the tool's own state; under tests and renders the composition root uses
  `NoAgentSessionFactsReader`, so no test reads the developer's files (§8). Spec: FR-TERM-84 amended; FR-TERM-89 is the
  reader.

## 2026-11-21 — Menu bar row content and matching rules (S52 D2–D4)
- **Who:** Supervisor (approved the Lead's plan on the PO's request); ADR form by Lead S52-2, 2026-11-24.
- **Context:** the row's second line, the Codex mapping and the process identity each had a privacy or reliability
  trade-off (`docs/slp/reports/S52-plan.md`).
- **Decision:**
  - **D2:** line 2 shows the tool name and the wait reason only, never assistant or question text.
  - **D3:** Codex is matched by `session_meta.cwd` and start time (no sqlite); an ambiguous match shows no context;
    Codex rows have no "waiting" state (its files do not record approval waits).
  - **D4:** the agent pid and process start time are read via libproc (start time guards pid reuse); argv stays unread.
- **Alternatives considered:** D2 the last assistant line or the pending question (more useful, but it is content);
  D3 Codex `state_5.sqlite` (needs libsqlite3 and one more file); D4 parsing argv for `--name` (argv can carry
  secrets).
- **Consequences:** a row never shows conversation text; two Codex sessions in one folder show no context; a Codex
  approval wait reads as Working or Idle, not "Needs you".

## 2026-11-21 — Menu bar row design calls (S52 Peer 2, accepted by the Supervisor)
- **Who:** Peer 2 proposed, Supervisor accepted (S52-next, 2026-11-21); ADR form by Lead S52-2, 2026-11-24.
- **Context:** the PO's screenshot: a busy row read Idle, raw glyphs in titles, a header repeating its row.
- **Decision:** (1) an explicit idle glyph ✳ keeps a row Idle even with recent output; (2) a group header is dropped
  when its single session's name equals the project, and a thin divider then parts it from the group above;
  (3) "Running <tool>" shows only while Working; (4) rows that need the user (Needs you, Error) sort first, stably.
- **Alternatives considered:** (1) let recent output win: the echo of the user typing into Claude's prompt would read
  as Working; (2) no divider: the render showed the header-less row reading as part of the group above; (3) keep the
  last tool after the turn ends: stale and misleading.
- **Consequences:** a Claude row's state follows the tool's file first, then the glyph; Codex rows rely on output
  recency, which updates on the panel's 60 s tick.

## 2026-11-24 — The reader's spec id is FR-TERM-89 (S52 integration)
- **Who:** Lead S52-2 (process call, per the coordinator's note).
- **Context:** S52 Peer 1 added the reader as FR-TERM-88 while main took FR-TERM-88 for secure input (KX-SKE, f80f471d).
- **Decision:** main keeps FR-TERM-88; the reader becomes FR-TERM-89 in the spec, traceability, code comments and here.
- **Alternatives considered:** renumber KX-SKE instead (already on main, referenced by its gate report).
- **Consequences:** S52 reports written before 2026-11-24 say FR-TERM-88 for the reader; they are history and stay.

## 2026-11-24 — Menu bar row: the branch is shown once, in the group header (S52 review 3a)
- **Who:** Supervisor (PO full authority 2026-11-24), on the Lead's proposal (Peer 3's suggestion).
- **Context:** the Supervisor's review of the states render: branches cut in the middle to different widths, stealing
  width from the title. Peer 3 moved the branch to the end of line 2, but it still repeated on every row of a project
  at different cut widths and cut "Running Bash" to "Running Ba…". The branch is the workspace's HEAD, not a
  per-session fact.
- **Decision:** the branch shows once in the group header ("project · branch", cut at its end). Only when the header is
  dropped (one session named as its project) does it show on that row's line 2, after the facts. Line 2 never cuts the
  activity text ("Running Bash", the wait reason) because of the branch. VoiceOver keeps the branch on every row.
- **Alternatives considered:** (B) keep the branch on every row's line 2: rejected, it repeats a workspace value per
  row and steals width; a fixed-width branch per row (cuts the wait reason); mid-cut on line 1 (the original defect).
- **Consequences:** rows gain width for the title and activity; a header-less project still shows its branch.

## 2026-11-24 — Menu bar context: no window smaller than the tokens in use (S52 review 3b)
- **Who:** Lead S52-2, on Peer 3's evidence.
- **Context:** the render showed "100% · 1.2M/1M". Evidence (structure only, `docs/slp/reports/S52-peer-3.md`): the
  catalog gives Opus 5.5 1M and Haiku 4.5 200k; the real peak usage seen is 967,538 for Opus 5.5; the usage sum
  (input + cache creation + cache read) is not double-counted. The cause was Peer 2's fixture only.
- **Decision:** when the tokens in use exceed the window, the window is not trusted: the row shows tokens only, no bar
  and no percentage; nothing ever shows over 100%. Fixtures use catalog windows.
- **Alternatives considered:** clamp at 100% (hides a wrong window); guess a 1M window (D1 forbids guessing); change
  CoreKit's `fraction` (the text would still print "1.2M/1M").
- **Consequences:** a model the catalog lists with too small a window shows tokens only until the catalog knows it.

## 2026-11-24 — Menu bar context bar colours and a quiet Idle chip (S52 review 3c, 3d)
- **Who:** Lead S52-2 (thresholds named in the Supervisor's review), built by Peer 3.
- **Context:** the bar was one blue at 62%, 91% and 100%; in light mode the Idle chip outweighed Working.
- **Decision:** bar fill accent below 80%, the sun's amber (`SunText`) from 80%, the deleted red (`StatusDeletedText`)
  from 95% (`Limits.menuBarContextWarningFraction`, `…CriticalFraction`); tests check the mapping and 3:1 non-text
  contrast in every theme. The Idle chip is the hover plate with secondary text (AA test still passes).
- **Alternatives considered:** the commit field's length-warning colours (text tokens of another feature); a new asset
  pair (more palette for no gain); Idle as text only (loses the chip shape in dark) or `ChipFill` (still heavy).
- **Consequences:** amber and red match the rail's "needs you" and error families; in light mode Idle reads almost as
  text, and Working, Needs you and Error clearly outrank it.

## 2026-11-24 — Menu bar branch placement details (S52 Peer 4, accepted by the Lead)
- **Who:** Peer 4 proposed, Lead S52-2 accepted after the renders.
- **Context:** the Supervisor's decision above left the header branch's colour, cap and the cut-or-hide point open.
- **Decision:** the header's branch uses the header's `SecondaryLabel` (one quiet line); it is capped at 160 pt and cut
  at its end; on a row (header-less group only) the branch keeps `AccentText`, is cut while ≥ 40 pt is left and hidden
  below that, after the activity text has its full width.
- **Alternatives considered:** `AccentText` in the header (pulls the eye from the rows); no cap (a long branch fills
  the header); `ViewThatFits` (all or nothing); no minimum (a stray "f…").
- **Consequences:** long branches cut at the same point in every header; on a very crowded header-less row the branch
  disappears visually, VoiceOver still says it.

## 2026-11-21 — Agent tổng: a default hub folder, no picker (S53)
- **Date / who:** 2026-11-21, Supervisor on the PO's request; implemented by the S53 Peer. Gone-folder fallback
  confirmed by the Supervisor on 2026-11-24.
- **Context:** The PO said: when the coordinator is clicked and no folder is set up, create a default folder and put the template files in it. Before this, Window → Coordinator opened a folder picker on first use. For a folder
  without `CLAUDE.md` it asked a setup question, and a stored project triggered a "looks like a project" alert
  (step 52; 2026-11-19). A stored folder that failed to open was kept (HUB-C, 2026-11-19).
- **Decision:**
  - Window → Coordinator opens no picker and no confirm dialog.
  - It uses the stored folder when that folder has the hub marker (`.claude/skills/agent-tong/SKILL.md`), or has
    neither the marker nor `CLAUDE.md` (a folder chosen in Settings that is not a project).
  - Otherwise (nothing stored, the folder is gone, or it is a project) it uses the default. That is the first of
    `Kite Hub`, `Kite Hub 2` … in the Documents folder from `FileManager` (`CoordinatorHub.defaultFolderName`, at most
    `Limits.coordinatorDefaultHubFolders` = 20) that is a hub, a folder without `CLAUDE.md`, or free (then created).
    A project, or a file with that name, is skipped and never written into.
  - The template is written without asking and create-only: an existing file is kept. The folder is stored only after
    it opens and the template is written. Errors (create, write, no free name) are shown and nothing is stored.
  - **A stored folder that is gone falls back to the default. This supersedes HUB-C's keep-it rule.**
  - A replaced stored folder (a project left untouched, or a folder that is gone) is named once in the hub window's
    banner (`CoordinatorHubNotice`, EN and VI). There is no alert.
  - Settings → General → Choose… keeps its picker and its project check. The setup confirm dialog and its strings
    are removed.
- **Alternatives considered:**
  - (a) Keep the picker and only pre-select a default folder. Rejected: the PO asked for no pointing step at all.
  - (b) Keep a gone stored folder, as HUB-C did for a volume that is not mounted. Rejected: the PO's rule is "not
    pointing at the right folder → make a default". The notice says which folder replaced it, and Settings can point
    back.
  - (c) Write into a stored folder that has its own `CLAUDE.md`. Rejected: a project is never written into (2026-11-19).
  - (d) Show an alert for the replacement. Rejected: the brief asks for a small notice that does not block.
- **Consequences:**
  - The first click always ends in a running coordinator, unless the disk refuses the folder.
  - A user whose hub sits on an unmounted volume gets `Kite Hub` instead and is told once. They change it back in
    Settings.
  - `Kite Hub` may appear in Documents without being asked for.
  - Spec FR-TERM-90; tests `AppTests/CoordinatorDefaultHubTests.swift` and `AppTests/CoordinatorLauncherTests.swift`.

## 2026-11-24 — Merge the runner gate (CI2) with one runner-only UI wait failure open (Supervisor, PO full authority 2026-11-24)
- **Context:** CI2's runner run 3 (https://github.com/guide-vinh/Kite/actions/runs/44852787402) passed the blocking
  gate with the same test counts as the local gate. Run 4, after merging main f80f471d
  (https://github.com/guide-vinh/Kite/actions/runs/45285111643), passed every package and 3405 of 3406 App tests;
  `EditorEmptyStateCardTests.theContentHidesUnderTheCardAndReturnsInPlace(card: .discard)` failed on the runner only
  ("not back after the .discard card"). It passes in every local gate, and CI2 changes no app code.
- **Decision:** merge CI2 into main now. The local gate stays the merge gate; the runner gate is the default way for
  Leads to gate without loading this Mac. The UI wait test goes to POL1 (which already works on the editor empty state)
  to make its wait event-driven, never a longer timeout.
- **Alternatives considered:** keep CI2 unmerged until the runner is fully green (blocks every Lead from using the
  runner for a test that CI2 did not touch); mark the test runner-skipped (hides a possible real race).
- **Consequences:** until POL1 lands, a runner gate can fail on that one test; Leads treat that single failure as
  known and say so in their hand-back.

## 2026-11-24 — Editor hint under popup cards, Run panel nits (POL1; Supervisor, PO full authority 2026-11-24)
- **Editor empty-state hint under popup cards.**
  - *Context:* the full-matrix layout audit had 22 contrast findings that predate S47 (S47-2 report). 17 come from
    the empty editor's hint ("Open folder", "Search everywhere"): a sliver showed beside the project switcher's and
    Search Everywhere's cards, and in High Contrast the hint under the scrim was dimmed below AA. The other 5 are the
    same hint under the branch popup's scrim. `CoveredTextProbe` never fires for SwiftUI text, because the hosting
    view that draws the text also draws the card and the scrim.
  - *Decision:* the hint hides while the project switcher (in this project's window), Search Everywhere or Quick Open
    is open (`hidesEditorEmptyState`), as it already did under Command History and the discard / amend cards. The
    audit also skips the contrast of text under the frontmost popup card's scrim (`ModalScrimCover`, AppTests): the
    last active `QuickOpenScrimView` in the window counts, and only while its card is presented. Text inside its card
    and text on the undimmed cutout (the branch button) are still judged. Text under the scrim is not readable
    content by design.
  - *Alternatives considered:* change only the audit. Rejected: that hides a real, visible sliver. Do nothing.
    Rejected: the findings stay as audit noise forever.
  - *Consequences:* the hint fades back with the card (`Motion.popupDismiss`, as before). A test (`ModalScrimCoverTests`)
    proves that faint text with no scrim, under a closing card's scrim, or inside the card is still found. Limit: a
    text drawn above the scrim but outside the card (none today) would be skipped too.
- **Run panel header buttons share one glyph.**
  - *Context:* the Tasks refresh button used `arrow.triangle.2.circlepath` and Problems' Run Again used
    `arrow.clockwise` (S47-2 open item).
  - *Decision:* both use `SymbolName.runRefresh` = `arrow.clockwise`, the standard macOS reload glyph.
  - *Alternatives considered:* the two-arrow circle for both. Rejected: elsewhere in Kite that glyph means "changed on
    disk" and branch progress. Keep two glyphs. Rejected: two looks for the same header-button role.
  - *Consequences:* Run Again and refresh look alike; their help tags and accessibility labels still tell them apart.
- **Vietnamese "Script" group header stays.**
  - *Context:* the EN header is "Scripts" and the VI one is "Script".
  - *Decision:* keep "Script". Vietnamese nouns do not inflect for plural, and it sits beside the tool names "Make"
    and "Swift" as a header, so "SCRIPT" reads naturally.
  - *Alternatives considered:* "Các script" (wordy for a header), or "Tập lệnh" (for developers, less clear than the
    loanword "script", as the VI UI keeps "commit" and "terminal").
  - *Consequences:* no string change.

## 2026-11-24 — POL1 round 2: branch popup hint, Run row glyphs, menu bar leftovers (Supervisor, PO full authority 2026-11-24)
- **The editor hint also hides under the branch popup.**
  - *Context:* after POL1 the audit skipped the hint under the branch popup's scrim, but a dimmed sliver of it
    ("…ywhere") still showed beside the card.
  - *Decision:* `hidesEditorEmptyState` includes `branchPopup.isPresented`.
  - *Alternatives considered:* leave it to the audit skip. Rejected: that hides a visible sliver.
  - *Consequences:* every popup card that leaves part of the hint visible now hides it.
- **Run task glyphs are fitted into their column.**
  - *Context:* at the row's point size the hammer (Make) is wider than the 16 pt glyph column. It reached about
    3 pt further left than the box and the Swift glyphs.
  - *Decision:* the glyph is drawn resizable and scaled to fit the column (column width × the glyph point size).
  - *Alternatives considered:* a leading-aligned glyph. Rejected: the hammer would then crowd the task name. A
    narrower Make symbol. Rejected: no clearer SF Symbol exists for "build target".
  - *Consequences:* the hammer and the Swift glyph are drawn slightly smaller; every task row icon lines up on both
    edges.
- **Menu bar: the "now" time in Vietnamese is "bây giờ".**
  - *Context:* "vừa xong" means "just finished", which is wrong on a Working row.
  - *Decision:* use "bây giờ". The other time strings ("%lld phút", "%lld giờ", "chưa tới một phút") are neutral and
    stay. EN "now" stays.
  - *Alternatives considered:* "vừa mới" (it still reads as a past event).
  - *Consequences:* the change is in the VI string only.
- **Menu bar: Codex rows have their own mark.**
  - *Context:* Codex rows borrowed Claude Code's sparkle.
  - *Decision:* `SymbolName.menuBarCodex` = `chevron.left.forwardslash.chevron.right`, a neutral code glyph in
    `SecondaryLabel`. Claude Code keeps the sparkle in `ClaudeBadge`.
  - *Alternatives considered:* `terminal`. Rejected: it reads as a plain shell tab. A brand logo. Rejected: not allowed.
  - *Consequences:* the terminal pill still shows the sparkle for Codex. That is out of this scope and can follow.
- **Menu bar: the VI chip "Đang chờ bạn" stays.**
  - *Context:* the chip was suspected of crowding its row.
  - *Decision:* keep "Đang chờ bạn". The renders (`s52-panel-*-vi-*`, both sizes, light and dark) show no crowding:
    a long name truncates before the chip, and the chip is no wider than "Đang xử lý".
  - *Alternatives considered:* "Chờ bạn". Kept in reserve: no need shown, and it is the terminal pill's wording too.
  - *Consequences:* none.

## 2026-11-24 — LC2: live-check AI checks use stubs; hub and session-facts checks are NOT RUN by definition
- **Who:** LC2 Lead (PO full authority 2026-11-24 via the Supervisor).
- **Context:** LC2 must verify AI sessions, FR-TERM-88/89/90 live without network and without touching the PO's real
  `~/Documents`, `~/.claude`, `~/.codex`. The app resolves Documents with `FileManager` (ignores HOME, proven by a
  child process) and the tools' session folders from the login-shell environment of the account.
- **Decision:** the harness drives builtin-only `claude`/`codex` stubs (also for `V1.claude` and `43.1`); network watch
  samples the copy's whole process tree. `L2.ai.facts`, `L2.hub.default`, `L2.hub.notice` are NOT RUN by definition;
  `L2.ai.inactive` is a manual part. `L2.ai.codexPill` judges the pill glyph by pixels (AX exposes only the label).
  Evidence goes to `build/evidence/LC2/<stamp>/` (`--round LC1` keeps the old folder).
- **Alternatives considered:** writing pid files into the real `~/.claude` (rejected: PO data); a debug Documents
  override in the app (rejected for LC2: app change outside scope; candidate for a later step).
- **Consequences:** FR-TERM-90 and the FR-TERM-89 facts stay covered by unit tests only until the app gets a test
  override; the live run needs a fresh `make release-build` (build/release/Kite.app is build 3, Nov 10).

## 2026-11-24 — POL2: Codex pill mark, Run rows answer the accessibility press (Peer, PO full authority 2026-11-24)
- **The terminal pill shows each agent's own mark.**
  - *Context:* POL1 gave Codex rows in the menu bar their own glyph, but the terminal pill still drew Claude Code's
    sparkle for every agent (`TerminalPillMark.claude` stood for any agent).
  - *Decision:* `TerminalPillMark.agent(TerminalAgentKind)` replaces `.claude`. One source for both places:
    `TerminalAgentKind.markSymbol` (`SymbolName.claudeSparkle`, `SymbolName.codexMark`, renamed from
    `menuBarCodex`) and `Palette.agentMark` (`ClaudeBadge` for Claude Code, `SecondaryLabel` for Codex). The pill
    draws the agent glyph in a frame of the measured width (`TerminalPillMeasure.agentMarkWidth`): SwiftUI lays the
    code glyph out up to 1 pt wider than its symbol image, and the pill measure must cover the drawn pill.
  - *Alternatives considered:* a `.codex` case beside `.claude`. Rejected: a third agent would need a third case and
    a third copy of the symbol choice. A Custom agent mark. Rejected: a Custom command is no agent Kite knows (no
    process rule finds it), so its pill keeps the running dot, which is already its own mark and borrows nothing.
  - *Consequences:* Codex pills are a few points wider than Claude Code pills (the code glyph is wider). Claude
    Code pills can change by at most 1 pt (the frame is the symbol image's rounded width).
- **The project rail shows the running agent's own mark** (Supervisor's follow-up, same defect class).
  - *Context:* the rail drew the Claude sparkle for a project whose only agent was Codex: the tile's disc, the
    expanded row's glyph and the hover hint's line (their labels already said Codex).
  - *Decision:* all three take `TerminalAgentKind.markSymbol` and `Palette.agentMark` for the project's agent. The
    tile's Codex disc is `SecondaryLabel` with the code glyph in the shell colour (`Palette.agentBadgeGlyph`, reads
    as cut out in light and dark; decorative like the white sparkle), fitted into a 9 pt box
    (`Layout.projectRailAgentGlyphBox`); the disc is held to 3:1 on every rail surface (new contrast pair). The hint's
    agent glyph is fitted into its 13 pt box, as the expanded row draws it. With Claude Code and Codex both running,
    the project's agent stays Claude Code (`ProjectTerminalStatus`'s existing rule, the same as a tab's
    `TerminalAgentKind.detect`), so the sparkle shows and the hint says "Claude running".
  - *Alternatives considered:* both marks side by side when both run. Rejected: the tile has one agent slot, the
    row's glyph strip would grow, and the hint's line would need a new combined string; one agent per project keeps
    one rule everywhere. Codex's disc in `ClaudeBadge` orange. Rejected: orange is Claude Code's colour.
  - *Consequences:* a Codex-only project reads as Codex everywhere in the rail and the switcher (which draws the
    row's glyphs); a mixed project reads as Claude Code, as before.
- **Run rows answer the accessibility press as a click does.**
  - *Context:* the LC2 harness found that Problems rows had no press action, so VoiceOver users could not open a
    problem. Task rows had only the named Run action.
  - *Decision:* a problem row's default accessibility action opens it (`RunPanelViewModel.open`, the click's route).
    A task row's selects it, as a click does. Running stays the named "Run" action and Return, so a VO-Space never
    starts a task by surprise. Labels are unchanged.
  - *Alternatives considered:* the task row's press runs the task (as Return and a double click do). Rejected: a
    click does not run it, and running is a side effect the user should ask for by name.
  - *Consequences:* SwiftUI now reports both rows with the button role. The hosted test
    `RunPanelAccessibilityPressTests` presses the real AX elements; it fails without the change.

### 2026-11-24: Kite is an ADE, terminal and agents first (Supervisor, PO full authority 2026-11-24)

- *Context:* PO direction, 2026-11-24: focus mainly on the terminal and support it well as an ADE, because from now on Kite is mostly for agents, and viewing code the traditional way will go away. Kite was already terminal first (11-11, 11-15). This statement goes further: agents running in the terminal become the main user, and reading code the traditional way fades.
- *Decision:* Kite's product goal becomes an Agent Development Environment.
  - Work is ranked by how well it serves agent sessions in the terminal:
    - running many sessions;
    - knowing which one needs the user;
    - reviewing what an agent changed (diff, git);
    - context and cost;
    - handing work between sessions (agent tổng).
  - The editor stays as a review and quick-fix surface. New editor authoring features (LSP-like help, refactors, rich editing) are dropped from the roadmap. Editor fixes are done only when a defect blocks review.
  - A roadmap, `docs/slp/plans/ADE-roadmap.md`, lists the gaps and the order.
- *Alternatives considered:*
  - Keep the IDE roadmap with terminal priority. Rejected: it spends effort on code authoring that the PO says will not be used.
  - Remove the editor. Rejected: a quick read and edit of a file an agent touched is still needed for review.
- *Consequences:*
  - `docs/slp/ROADMAP-ide.md` editor steps (45, 48) are parked.
  - New features are judged against Claude Code and Codex sessions first.
  - TEMB (embeddable terminal) fits this direction and continues.

### 2026-11-24: ADE roadmap order approved (Supervisor, PO full authority 2026-11-24)

- *Context:* `docs/slp/plans/ADE-roadmap.md` lists the gaps G1–G10 for the ADE direction.
- *Decision:* Build in this order:
  1. G1, the engine flip.
  2. G2, "what this session changed".
  3. G3, the sessions overview with a "next session that needs you" key.
  4. G4, resume after quit.
  5. G5, one worktree per agent session.

  G6, G8, G9 and G10 are fill-ins. G7 waits for G1. G1 starts after LC2, and the default flips only when LC2's terminal rows pass on `.kite`. At most two tracks run at once, TEMB being one of them. The `01-product.md` wording lands with G1.
- *Alternatives considered:*
  - G3 first, because it is the most visible. Rejected: G2 gives the board its "Review" action, and G1 halves the cost of the later engine work.
  - G5 early. Rejected: it writes to repos, and its value shows only through G2 and G3.
- *Consequences:* the parked and dropped editor steps are listed in the roadmap §3.

## 2026-11-24 — The terminal becomes embeddable: a `TerminalUI` product in `Packages/TerminalKit` (TEMB; Supervisor, PO full authority 2026-11-24)
- *Context:* The PO wants Kite's terminal usable by another macOS app. The engine (`TerminalCore`, `PTYSpawnSupport`,
  `TerminalKit`) already builds as a standalone package. But 127 App files (7.2k lines) still hold the terminal's
  SwiftUI host, tab lifecycle, secure input and strings, entangled with Kite settings, AI sessions and design tokens.
- *Decision:* Add a `TerminalUI` library target to the TerminalKit package. Its public surface is one view
  (`TerminalSurfaceView`), one session controller (`TerminalSurface`), a fixed `TerminalEmbedConfiguration` and a
  `TerminalEmbedHost` protocol. Through that protocol the host decides the environment, appearance, link opening,
  secure-input policy and shell integration. The host maps shortcuts to `perform(_:)`. TerminalKit keeps depending
  on CoreKit. The `Kite*` engine names stay. A `TerminalEmbedDemo` app target that depends only on `TerminalUI`, and
  an import-boundary test (`PackageBoundaryTests`), keep the package honest. The tab strip stays in the App for now.
  Steps 1-6 of `docs/slp/plans/TEMB-plan.md` approved; step 7 (the tab strip) deferred until a real second host
  needs tabs.
- *Alternatives considered:*
  - Protocols into TerminalKit. Rejected: ProcessKit and the App would depend on a feature kit (CLAUDE.md §2).
  - A separate `TerminalContracts` package. Rejected for now: about 70 files change and no host needs it yet.
  - Renaming the `Kite*` types. Rejected: about 760 references and the spec ids change, for no behavior change.
  - Moving the tab strip now. Deferred: it makes 66 references to Kite design tokens and would need its own token
    protocol and a full render audit.
  - A separate repository. Rejected: it adds a version pin and a release process for one consumer.
- *Consequences:*
  - A host embeds one terminal with two local packages and SwiftTerm.
  - Kite's `TerminalTab` wraps a `TerminalSurface`, and Kite's features (agents, attention, menu bar, restore) stay in
    the App.
  - Terminal strings split between `TerminalUI.xcstrings` and `Terminal.xcstrings`.
  - `make build` also builds the demo.
  - Building the demo registers `com.kite.TerminalEmbedDemo` with LaunchServices, as every Xcode app build does, and
    the demo's hosted test windows show on screen for about 6 s during `make test`.
  - A later host that wants tabs needs step 7.

## 2026-11-24 — TEMB: Kite's terminal state views stay in the App; the package ships a plain default (TEMB Lead, PO full authority 2026-11-24)
- *Context:* Step 2 could not move `TerminalErrorView`, `TerminalLoadingView`, `TerminalFallbackNoticeView`,
  `TerminalExitBarView` and `TerminalBellFlashOverlay`: they use Kite's themed palette, `uiScale` and the shared
  state views. Moving them as they are would pull Kite design tokens into `TerminalUI`.
- *Decision:* Those five views stay in the App. `TerminalSurfaceView` draws the terminal and takes the host's status
  chrome (error, loading, exit, bell) through a view-builder parameter. A convenience initializer uses a plain
  default built from semantic system colors and the package's own strings, for hosts with no chrome of their own.
  Kite passes its existing views, so its look is unchanged. No `TerminalUIStyle` token protocol for now.
- *Alternatives considered:* A host-supplied `TerminalUIStyle` in `TerminalAppearance`, so the Kite views can move.
  Deferred: it is the same design-token problem as step 7 (the tab strip), would change how Kite's views read their
  colors, and needs a full render audit. Revisit it together with step 7.
- *Consequences:* A host gets working error and exit states for free, in system style. Kite's state views keep their
  pixels. The package holds no Kite tokens, and the boundary guard enforces that.

## 2026-11-24 — TEMB step 3: how `TerminalSurface` keeps Kite's callback order (TEMB Peer B, PO full authority 2026-11-24)
- *Context:* Kite's `launch` wired every new session in a fixed order (exit, bell, command recorder, shell
  integration status, agent state, viewport movability, secret prompt), several of them chaining the callback set
  before. The session lifecycle moves into `TerminalSurface`; that order must not change.
- *Decision:* The surface sets its own `onExit` first, then calls the host's `prepareSession` hook (Kite's
  `wireSession`, the same calls in the same order), then shows the session, then calls `onSessionAttached` (the tab's
  bell, agent and status reset), then starts it; a failure calls `onFailure`. `TerminalSurfaceCallbackOrderTests`
  pins it. Three API additions to plan §3: the host's `sessionConfiguration(...)` (default built from `appearance`;
  Kite keeps `TerminalConfigurationFactory`, so every configuration is byte-identical), `shellIntegration` as a
  `Result` (the install failure reaches the session, S2), and `start(in:launch:)` / `restart(in:)` for a host that
  already holds the environment (Kite's loader; the launch is an autoclosure read only once a shell exists).
- *Alternatives considered:* Wiring after `start()` (rejected: callbacks could be missed and the exit order would
  change); one event enum instead of three hooks (rejected: the hooks run at different points of the order).
- *Consequences:* Kite's `TerminalAppearanceSync` still pushes theme, font and cursor to the sessions itself;
  `surface.apply(_:)` is for other hosts. Kite's ⌘-click links still go through the providers the composition root
  builds; `KiteTerminalHost.open(_:)` declines, since only the package default provider asks it.

## 2026-11-24 — G1: Kite keeps whole-device-pixel rows; the 24 vs 23 rows of B1 is not a bug (G1 Lead, PO full authority 2026-11-24)
- *Context:* The TEMB demo showed 24 rows on the Kite engine and 23 on SwiftTerm in the same view. G1-B1 measured
  both engines in a hosted window (`docs/slp/reports/G1-B1.md`). The PTY size and the grid agree at spawn, at the
  first layout and at the first prompt on both engines. The difference comes from the cell height: SF Mono 13 pt is
  15.31 pt. Kite rounds it up to whole device pixels (15.5 pt at 2×, ADR 0031 D6). SwiftTerm v1.19.0 rounds it up
  to whole points (16 pt). Rows differ for some view heights, such as 372–383 pt. The early wrap seen in the demo
  was a separate bug, an EL rule, fixed in G1-B1.
- *Decision:* Keep Kite's rounding. In those heights Kite shows one more full row in the same space. No row is cut,
  and each engine's PTY matches its own grid.
- *Alternatives considered:* Round to whole points as SwiftTerm does. This is a one-line change in
  `TerminalCellMetrics`, but rows would be 3 % taller and no row would be gained. Rejected: matching is not a
  correctness need, and it would change the row count of existing Kite users.
- *Consequences:* Screenshots of the two engines may differ by one row. A test that compares the row counts of the
  two engines must allow for this.

## 2026-11-24 — G1-B2: a line editor's line keeps its rows on a width change; only EL 2 ends a soft wrap (Peer G1-B2, PO full authority 2026-11-24)
- *Context:* After the TEMB demo's font change (86 to 59 columns) the Kite engine showed one prompt line twice. zsh
  (captured in a PTY) redraws on SIGWINCH by moving up the rows it counted between the prompt's start and the cursor
  at the old width, then `CR`, `CSI J` and the prompt. The Kite reflow (T13, ADR 0031 D4) wrapped the prompt's line
  again and moved the cursor with its text, so the redraw started one row too low (a copy above it) when narrowing and
  one row too high (the line above erased) when widening. Separately, `CR EL 0` from column 0, which zsh sends after
  the terminal wraps a typed line, ended that line's soft wrap (T13 fix round 3), so a typed command split in two.
- *Decision:* While bracketed paste is on and the normal screen is shown (a line editor waits at the cursor), reflow
  keeps the grid rows of the cursor's logical line row for row, cropped or padded, the cursor on its row with its
  column clamped, as SwiftTerm and xterm.js always do. Every other line, and the cursor's line without a line editor,
  wraps again as before. Of the line erases only EL 2 ends the continuation of the row above; EL 0 from column 0 and
  EL 1 through the last column keep it, as in xterm and SwiftTerm (ED keeps the round-3 rule, so `clear` still
  separates history from the prompt).
- *Alternatives considered:* Always keeping the cursor's line (SwiftTerm's rule): breaks T13's exact round trip for a
  program that printed a partial line and is not redrawing, and 27 tests that pin it. Wrapping the line but keeping
  the cursor's row offset: leaves stale continuation rows under a `CR` redraw (progress bars). Using OSC 133 marks
  only: plain shells without Kite's integration would keep the bug.
- *Consequences:* While editing, a narrowed prompt line is cropped until the shell redraws it (it always does on
  SIGWINCH). `ZshResizeParityTests` pins TerminalCore to SwiftTerm on captured zsh resizes, exactly.

## 2026-11-25 — G2: session baseline as a tree object written through a temporary index (Supervisor, PO full authority 2026-11-24)
- *Context:* ADE roadmap G2: when an agent runs in a Kite AI tab, the user must review what that session changed,
  apart from the rest of the dirty tree and the user's own earlier edits. Kite must not change the user's index,
  worktree or refs (`CLAUDE.md §5`), and the diff must include files the agent created (untracked).
- *Decision:* At AI session start GitKit (`CLIGitSnapshotService`, protocol `GitSnapshotting` in CoreKit) copies the
  user's index (when it exists, for its stat cache) to a private temporary file, then with `GIT_INDEX_FILE` set to it
  runs `git add -u`, adds the untracked, not ignored files below `GitKitLimits.snapshotMaxFileBytes` with
  `--pathspec-from-file -z` and literal pathspecs, and `git write-tree`. The tree id is the baseline, kept with the tab
  in memory. Review takes a second snapshot of now the same way and lists `git diff-tree -r -z --name-status
  --find-renames <base> <now>`; one file's diff is `git diff <base> <now> -- <path>` in the existing diff tab. Too
  many or too large untracked files give no baseline and a readable reason. The command waits for the baseline up to
  a named limit; later baselines (and those for agents started by hand) are marked "taken after the start".
- *Alternatives considered:* `git stash create`: needs a commit, skips untracked files unless `-u`, which really stashes;
  and it writes a commit. A hidden ref (`refs/kite/...`): survives gc but adds a ref to the user's repository, which
  the brief rules out. `git diff <tree>` against the worktree: does not show untracked files created after the
  baseline. Copying files to a cache folder: duplicates the project on disk and needs its own diff. An empty temporary
  index with `git add -A`: rehashes every file, slow on 50k-file repositories.
- *Consequences:* Each snapshot writes unreferenced loose objects (only for changed and untracked content); normal
  `git gc` prunes them after its expiry (two weeks by default), so a baseline older than that may be lost if the user
  runs gc, and the diff then fails with a readable error. `git add` applies the repository's clean filters (such as
  LFS), as the existing worktree diff already does. Two sessions in one tree each keep their own baseline; the view
  says changes may include the other session's. Every untracked file left out (too large, nested repository, not a
  regular file, vanished, unreadable) is reported with its reason and counted in the session view (Supervisor
  2026-11-25, no silent drops). G4 may persist the baseline later.

## 2026-11-25 — G3: the sessions board is an overlay card, not a fourth sidebar segment (G3 Lead; Supervisor, PO full authority 2026-11-24)
- *Context:* ADE roadmap G3 asks for one in-window board of every agent tab across the open projects. Each row shows the
  agent, its state and wait reason, context, project and branch, and last activity. Click or ↩ jumps to the tab, and a
  Review action opens G2's session changes. The brief preferred a form that stays visible while the user works in a
  terminal. The Supervisor added a condition: a fourth sidebar segment changes the three-chip navigator the PO approved
  at step 47, so it may be chosen only if it fits at Extra Large text in the narrowest sidebar with no truncation.
- *Decision:* The board is an **overlay card** over the project window, like Quick Open and Command History. A key and
  a menu item open it. ↑/↓ select, ↩ jumps to the tab focused, a key reviews the row, and Esc closes it and gives the
  keyboard back. Its rows are the shared `MenuBarSessionRow`s from `MenuBarSessionsSnapshot`. The global "Next Session
  That Needs You" key (oldest waiting first) works without opening the board.
- *Evidence:* G3-B phase 1 rendered both forms with `kiteSky-medium-light` and `kiteSky-extraLarge-dark`. The fit test
  (`SessionsBoardFitTests`) ran at Extra Large in the 286 pt sidebar:
  - The four labelled chips need 485 pt (EN) or 460 pt (VI), so the navigator falls back to its compact row and three
    chip labels disappear.
  - All 7 session names were cut, for example "Port the parser" needs 117 pt and gets 66 pt.
  - 5 of the 7 context lines were cut, and the long branch got 136 of the 484 pt it needs.
  - The step-47 `SidebarNavigatorFitTests` failed at every text size.

  The overlay showed every name, state, reason and context in full at both sizes.
- *Alternatives considered:*
  - A fourth sidebar segment. It stays visible beside the terminal, but it is rejected: it fails the fit condition by
    a wide margin and breaks the approved navigator.
  - A wider minimum sidebar. Rejected: it takes width from the terminal, which is the ADE's main surface.
  - A tab in the bottom panel. Rejected: the bottom panel is the terminal, so the board would hide the terminal it is
    meant to sit beside, and it has no room for a second tool window in the layout.
  - A separate floating window. Rejected: it is a new window type with its own focus and Spaces rules, for the same
    content.
- *Consequences:*
  - The board does not stay on screen while the user types. Two things that already exist give the always-visible
    signal: the menu bar icon (attention state, FR-TERM-83) and the terminal pills. The global next-needs-you key gives
    the one-keystroke path.
  - The card takes the keyboard only when the user opens it. Updates never move focus.
  - The navigator stays at three chips, so step 47's design and fit tests are unchanged.
  - The card's list scrolls, and its height is limited by the window.

## 2026-11-25 — G4: Resume after quit is an offer under the restored tab, typed only on a click (G4 Peer, PO full authority 2026-11-24)
- *Context:* ADE roadmap G4. A tab that ran Claude Code or Codex comes back as a plain shell after a relaunch. The brief
  asks for a Resume action typing `claude --resume <id>` / `codex resume <id>`, and a "Resume AI Session…" command
  typing the bare picker. The id must come only from the files Kite already reads (FR-TERM-89), never from message
  text, and nothing may start on its own.
- *Decision:*
  - Each tab keeps the agent running in it (`TerminalTab.runningAgent`): the kind from the probe rounds, the id from
    the facts. The tab record (version 4) stores `agentKind` (a name, so an unknown kind decodes and offers nothing) and
    `agentSessionID`. When the agent ends, the record forgets it, so only a tab that still ran an agent at quit offers
    Resume.
  - The id is typed only when it has a UUID's form (both tools use one) and then through `ShellWord`; anything else,
    or no id, types the tool's picker. ProcessKit already keeps only ids of ASCII letters, numerals and `-`.
  - The offer is a slim bar under the restored tab's terminal in the exit bar's look, with Resume and "×". It never
    takes the keyboard. It goes on Resume, on "×", or when an agent is seen in the tab; an offer not taken is offered
    again at the next launch.
  - Resume and the command share the coordinator's typing path (`typeAgentLine`, moved out of `+Coordinator`): the
    shell must be idle, the tool found in the login shell, then the line is typed. A busy shell shows a notice
    ("Resume types its command at the shell prompt…"). The resumed session takes a fresh G2 baseline.
  - The command is File → Resume AI Session… (⌃⌥⌘T, both presets), right after New AI Session. It types the picker
    for the agent the selected tab's offer names, else the last-used agent; Custom counts as Claude Code.
- *Alternatives considered:*
  - Resume automatically at launch. Rejected by the brief: an agent must never start without the user.
  - Read the id at quit time straight from the tool's files. Rejected: the brief allows only the facts Kite already
    reads, and quit must stay fast. Amended (Supervisor review): while the facts are not wanted (menu bar icon off,
    no board), the probe round reads an agent tab's id alone (`AgentSessionFactsReading.sessionID`: pid file or the
    rollout's first line), only until it is known, never for a tab without an agent.
  - A banner at the top of the panel, like New AI Session's notice. Rejected: the offer belongs to one tab; a panel
    banner would name the wrong tab once the user switches.
  - Keep the offer after the agent ran and ended in the restored tab. Rejected: that session was resumed or replaced.
  - ⌃⌥⌘U for the command. Rejected for ⌃⌥⌘T, next to New AI Session's ⇧⌘T in the agent key family.
- *Consequences:*
  - An older build reading a version 4 record does not restore the tabs (its readable versions stop at 3), as with
    every earlier version bump.
  - A live check (quit and relaunch with real Claude Code and Codex tabs) is still needed: FR-TERM-94 stays Partially.

## 2026-11-25 — The restore-feed timing budget stays at 50 ms on a Debug build; the runner failure stays report-only (G10a; Supervisor, PO full authority 2026-11-24)
- *Context:* `RestoredScrollbackFeedTimingTests/kiteFeedsTheLargestRestoreWithinTheBudget` failed on the gate runner
  in the G2, G3 and G4 gates. G10a measured it. It is not a regression: the median was 47.4 ms at `61394b2c` and
  47.2 ms at HEAD on this Mac, against a 50 ms budget. The test times a Debug build. The runner (MacBook Air) is
  about 1.5× slower. A Release build feeds the same restore in about 3 ms. The fix `c53a829f` cut the Debug cost by
  23 % (median 36.2 ms here), but the runner still measures 53–57 ms.
- *Decision:*
  - Keep the 50 ms budget and keep the test on the Debug build.
  - The timing tests remain report-only in the gate (PO 2026-11-21), so a runner failure of this test does not block.
  - This Mac is the reference machine for the budget.
- *Alternatives considered:*
  - Time an optimized build, like the `perf-*` targets. Rejected for now: at about 3 ms against 50 ms, that would in
    effect relax the check. If it is done later, it needs a new, tighter budget for the optimized build, and the PO
    sees the numbers.
  - Raise the budget or add tolerance. Rejected: that relaxes the test.
  - Fund more Debug-speed work in the parser and writer. Deferred: the cost left is spread out, with no single big
    item. It can return as part of G10's soak work.
- *Consequences:*
  - Runner gate summaries keep showing this one timing failure until G10 or a later optimized-build budget
    resolves it.
  - Any change that pushes the median on this Mac above 50 ms is a real regression and must be fixed.

## 2026-11-25 — G5: a new worktree goes in a `<repo>-worktrees` sibling folder; removal needs a consent that names the loss (G5 Lead; Supervisor, PO full authority 2026-11-24)
- *Context:* "New AI Session in New Worktree…" makes a linked worktree per agent session. The brief asks for a sibling
  folder next to the repo, resolved at runtime, and a removal that never uses `--force` without a second confirmation
  naming what is lost. The repo may itself be a linked worktree, a bare repo or a submodule.
- *Decision:*
  - Location: `<parent of the main worktree>/<main worktree folder name>-worktrees/<branch slug>`, the slug being the
    branch name with `/` turned into `-`. From a linked worktree the folder sits next to the main worktree; for a bare
    repository the bare folder takes the main worktree's place. The sheet shows that real folder for a valid name and
    no folder for an invalid one.
  - Refused with a readable reason: not a repository, a submodule, an existing target path, an invalid name, a name
    that collides with a branch (case-insensitively, including `a` vs `a/b`) or a folder in the container.
  - Removal takes a `GitWorktreeRemovalConsent` (`.clean`, `.keepingUnmergedCommits`, `.discardingChanges`). The
    service runs git only when the consent equals the fresh check's `requiredConsent`; only `.discardingChanges`,
    given in the second dialog that names the files, adds `--force`. Main and locked worktrees are never removed.
    No branch is ever deleted.
- *Alternatives considered:*
  - Inside the repo (`.kite/worktrees/` or `.git/`-adjacent). Rejected: the folder would show in the file tree and in
    `git status` of the main worktree, and tools scanning the repo would see every agent's copy twice.
  - A Kite-owned folder in Application Support. Rejected: the user cannot find the worktree in Finder or the shell
    next to the repo, and the brief asks for a sibling.
  - A Bool `discardingChanges` on removal (G5-B first cut). Rejected in review: a clean tree with unmerged commits had
    to pass "discard changes", so the API did not say what the user agreed to.
- *Consequences:*
  - A submodule cannot get worktrees from Kite (its sibling folder would sit inside the superproject's tree).
  - A worktree that changed between the dialog and git (became dirty) is refused, not removed with force.
  - The `-worktrees` container stays after its last worktree is removed (Kite never deletes a folder it did not make
    in the same action).

## 2026-11-25 — G5: the base branch is recorded as `branch.<new>.kiteBase` in the repository config (G5 Lead; Supervisor, PO full authority 2026-11-24)
- *Context:* G2 must offer the worktree branch's diff against its base branch, and the removal check counts commits
  not in the base. Git does not record where a branch started from.
- *Decision:*
  - At creation, in the same user action, Kite runs `git config branch.<new>.kiteBase <branch it started from>`.
    Absent (detached start, older worktree, unset), the base falls back to the main worktree's current branch.
  - If that config write fails after `git worktree add` succeeded, the worktree counts as created: the service throws
    `.worktreeBaseNotRecorded`, and the app opens the worktree with its AI tab as usual and shows that notice in the
    new project's banner (tests: GitKit `GitWorktreeRemovalInvocationTests` `aFailedBaseRecordThrowsBaseNotRecordedAfterTheAdd`, `WorktreeSessionLauncherTests`
    `aBaseThatWasNotRecordedOpensTheProjectWithANotice`, `WorktreeNamePromptTests`).
- *Alternatives considered:*
  - `branch.<new>.merge` / upstream tracking of the local base. Rejected: it changes what `git pull` and `git status`
    do for the user's branch.
  - A Kite-side store (UserDefaults or a file). Rejected: it goes stale when the branch is renamed or deleted outside
    Kite; git drops the `branch.<new>` section with the branch.
  - Roll back the worktree when the config write fails. Rejected: removing a folder git just made, without the user,
    is a destructive operation not tied to an explicit action; the fallback base still works.
- *Consequences:*
  - The key is visible in `.git/config`; `git branch -m` carries it, `git branch -D` drops it.
  - A wrong fallback base only changes which commits count as unmerged and what "Against <base>" shows; nothing is
    removed on it without the dialogs.

## 2026-11-25 — G5: linked worktrees are grouped under their main repo on the rail (G5 Lead; Supervisor, PO full authority 2026-11-24)
- *Context:* Each worktree opens as its own project. The rail can show them as ordinary tiles marked as worktrees
  (variant A) or as children under the main repo's tile (variant B). Both were built behind a switch and rendered
  collapsed and expanded in `kiteSky-medium-light` and `kiteSky-extraLarge-dark` (G5-C phase 1).
- *Decision:* Variant B. In the expanded rail each worktree is an indented row under its main repo with its branch
  name in full; in the collapsed rail smaller child tiles join the parent tile and take its avatar colour. A worktree
  whose main repo is not open shows as its own marked tile. Drag moves the group as one; a child stays in its group.
  A child tile shows at most two marks (agent state first); the rest is in the expanded row and the accessibility
  label.
- *Alternatives considered:*
  - A, own projects with a branch glyph and "harbor · ai-session-1" text. Rejected: the glyph crowds the agent and bell
    marks on a collapsed tile, and the repo prefix cuts the branch name in the expanded row.
  - A disclosure (collapsible group). Rejected: hides running agents; the rail's job is to show them at a glance.
- *Consequences:*
  - Rail order and drag rules gain a group level; the overflow "+N" counts children like tiles (never a cut tile).
  - The main repo's tile colour identifies its worktrees; two repos with the same colour remain told apart by group.

## 2026-11-25 — G6: context over time is sampled in memory per agent process; the warning reuses the bar's 80% threshold (G6 Peer, PO full authority 2026-11-24)
- *Context:* G6 asks for a sparkline of an AI session's context and a "near the window" warning on the sessions board
  and menu bar rows, with no cost shown, nothing fake when usage is unknown, and the samples in memory only.
- *Decision:*
  - A pure `AgentContextSampler` per terminal tab, fed by the probe round that already reads the facts (FR-TERM-89),
    on the panel's injected clock: one sample per 30 s at most (`Timing.agentContextSampleInterval`), unchanged values
    skipped, 120 samples kept (`Limits.agentContextSampleCap`), only with a known and trusted window.
  - The series key is the terminal session plus the agent process (pid and start time), so a new agent or a resumed
    session (G4) starts over. While the facts are not read (no menu bar icon, no board) the series is kept but not
    fed; it is forgotten when the tab's agent ends or the shell restarts.
  - The sparkline is evenly spaced per sample (each change), on a fixed 0…100% scale, ending at the current value.
  - The warning ("Near limit", triangle glyph, VI "Gần giới hạn") starts at `Limits.agentContextNearWindowFraction`,
    set to the bar's existing warning fraction (80%), so colour, glyph and word change together. It sits on the shared
    context line, so the board and the menu bar get the same piece.
- *Alternatives considered:*
  - Plotting by wall time. Rejected: a session idle for an hour would draw a long flat line and squeeze the changes
    that matter into a few pixels.
  - Sampling every probe round (2 s). Rejected: 120 samples would cover 4 minutes.
  - A separate, higher warning threshold (e.g. 90%). Rejected: the bar would turn amber with no word for 10 points.
  - Keeping a series across a resume by session id. Rejected by the brief: a resumed session starts a fresh series.
- *Consequences:*
  - The series has gaps while nobody looks (sampling runs only while the facts are wanted).
  - The context line gets wider by the sparkline (36 pt) and, near the window, the warning; the text after it is cut
    sooner in the 360 pt menu bar panel.

## 2026-11-25 — G9: a handoff to the coordinator is a facts-only file in `<hub>/handoffs/`, pointed to by a typed line that Kite never sends (G9 Peer; Supervisor, PO full authority 2026-11-24)
- *Context:* G9 lets the user pass an agent tab's work to the coordinator (agent tổng, step 52) without copy and paste:
  from a terminal tab's context menu, a sessions board row (G3) and a command. Writing into another session's prompt
  must be an explicit click, shown first. The coordinator runs Claude Code in the hub folder, reads with Read (Bash is
  denied there) and already has the hub on its path.
- *Decision:*
  - **Format and place.** One Markdown file per handoff, `<hub>/handoffs/<yyyyMMdd'T'HHmmss'Z'>-<slug>[-n].md`: UTC
    time first so names sort by when they were written; an ASCII slug of the project folder (accents folded, `đ` as
    `d`, at most 40 characters, `session` when nothing is left); `-2`, `-3` … up to 50 for the same second. Fixed
    English field names (a format the agent reads, like the typed `claude` line; not UI text): Created, Project,
    Branch, Agent, Resume id (only a UUID), State, Waiting for, Context; then "Changed files in this session" (G2's
    baseline, capped at 200, every path a JSON string) and the user's note. Nothing else: no terminal output, message
    text, environment variables or file contents.
  - **Never overwrite.** The free name is picked when the sheet opens (so the sheet shows the exact file and line) and
    written with `.withoutOverwriting`; a file (or dangling link) that appeared meanwhile is left alone and the banner
    says so, with nothing typed.
  - **Type, do not send.** On "Save and Type Line" Kite writes the file, opens or focuses the coordinator through
    Window → Coordinator's path (its tool check and shell-ready typing of `claude`), waits up to 30 s
    (`Timing.hubHandoffAgentWait`) for Claude Code in the coordinator tab's foreground, then pastes one line,
    `Read the handoff file <ShellWord path> and take over that task.` (EN or VI by the app's language), with no Return.
    The user reads it in the hub tab and sends it. Not typed in time: the file stays, the banner names it.
  - The hub is the stored `AppSettings.aiCoordinatorFolder` when it is the hub or may become one; none stored (the
    coordinator was never opened and none chosen) disables the command with a reason that points to Settings.
  - The hub template's skill gains a short "A handoff from Kite" section (new hubs only; existing hubs keep theirs).
- *Alternatives considered:*
  - Send the line with Return. Rejected: the brief's rule; another session's prompt changes only on the user's own
    Return, after reading it there.
  - Put the facts in the typed line itself. Rejected: long, multi-line text in a prompt; a file can be re-read later,
    and the line stays short and checkable.
  - Start `claude "<prompt>"` in a new hub tab. Rejected: it submits the prompt at once.
  - JSON instead of Markdown. Rejected: the coordinator and the PO both read it; Markdown with JSON-quoted paths is
    unambiguous enough and readable.
  - Localized field names. Rejected: the file is a format for an agent; only the note is the user's language.
  - Use the default hub (`Documents/Kite Hub`) when none is stored. Rejected: writing into a folder the user never
    chose or opened; the reason names Window → Coordinator, which sets it up once.
- *Consequences:*
  - The command needs a running agent in the tab (the board's row gives its state); a tab whose agent has quit is
    not offered.
  - Handoff files accumulate in the hub; Kite never deletes them (the coordinator is told not to either).
  - A coordinator that is busy gets the line pasted into its input box, behind what it is doing; one that never starts
    gets nothing typed.
  - Spec FR-TERM-98 (Partially until a live round trip with a real hub) and FR-TERM-99.

## 2026-11-25 — Scope of the Supervisor's full authority: deletion and release need the PO (Supervisor; PO via the coordinator)
- *Context:* On 2026-11-24 the PO gave the Kite Supervisor full authority, with each decision logged here. On 2026-11-25 the PO confirmed the scope through the coordinator session (agent tổng): everything is the Supervisor's call **except** (1) deleting anything (files, branches, worktrees, apps, data) and (2) release (notarize, publish). Push stays the Supervisor's own call.
- *Decision:*
  - Deletions and releases go to the PO first, either directly or through the coordinator. This covers the post-merge worktree and branch removal in CLAUDE.md §9.9: merged worktrees stay on disk until the PO approves their removal, one batch at a time. A standing approval for post-merge cleanup is requested.
  - Agents may still remove what they themselves created in the session scratchpad or in their own `build/` output, because a test or render run cannot work without that. They never delete branches, worktrees, apps or user data.
  - The Supervisor pushes `main` after a clean gate plus the credential and `.pen` scans, as before.
- *Alternatives considered:*
  - Keep cleaning worktrees after every merge, per §9.9. Rejected: the PO narrowed the authority.
  - Ban agents from deleting even their own temporary files. Rejected: test and render runs could not run. This reading is reported to the PO for confirmation.
- *Consequences:*
  - Merged worktrees pile up on disk between approvals, so free space is checked at each milestone.
  - Release steps (`make install` excluded; notarize and publish) wait for the PO.

## 2026-11-25 — G11: an image path printed in the terminal opens in an image viewer pane over the terminal, inside the project or not (G11 Peer, PO full authority 2026-11-24)
- *Context:* PO: when Claude Code makes images to review and prints their paths, Kite cannot show them; the user opens
  Finder. Measured before the change (report G11, step 1): on both engines a bare image path outside the project was
  detected but ⌘-click did nothing (the step 50 rule opens bare paths only inside the project), `~/` paths never
  resolved, paths with spaces were not detected, and a project-relative image opened as an editor tab, visible only
  while the editor area is shown (not with Maximize Terminal). The ADE ADR keeps code viewing as review support.
- *Decision:*
  - **Detection** (`TerminalImagePathDetector`, pure): an image extension the viewer decodes, ending a path; quoted
    text with spaces, or an unquoted run joined back over at most 4 spaced words to one starting with `/` or `~/`;
    soft wraps, backticks, quotes, trailing `:` `)` `.` handled. A joined guess counts only if the file exists.
  - **Opening:** ⌘-click (the existing link gesture) or the context menu's Open Image / Quick Look, on both engines.
    The file is resolved off the main actor (`~/` under home, relative against the shell's folder, then the project
    root) and shown inside or outside the project: an image is only shown, never launched. The ⌘-hover underline waits
    for the file, as for bare paths. A missing file opens the viewer with a message; nothing opens by itself.
  - **Placement:** a pane over the trailing half of the terminal panel's tab area (whole panel below 2 × 240 pt), not
    an editor tab and not a split that resizes the terminal. It works with the editor area hidden or the terminal
    maximized. It takes the keyboard on open (the user asked for it); ←/→ step through the images the tab printed,
    in print order (each once, at its last printing); Esc or Close gives the keyboard back to the terminal.
  - **Reload:** the shown file's fingerprint is read every 0.5 s while the viewer is open (one `stat` off the main
    actor); a change decodes it again, so an agent re-rendering the same path is seen at once.
  - Open Last Image in Terminal Output, ⌥⌘I in both presets (`.terminal` context): the newest image the focused tab
    printed, from its scrollback text (last 20 000 lines, 4 MiB).
- *Alternatives considered:*
  - The editor area (an image tab, as project-relative images opened before). Rejected: hidden in the terminal-first
    layout (Maximize Terminal restores the layout first, which moves the user's panes), adds a tab per render to the
    tab strip and the remembered tabs, and stepping between images does not fit tabs. Rendered for comparison
    (`g11-editor-*`).
  - A side-by-side split beside the terminal. Rejected: opening and closing an image would resize the PTY, so Claude
    Code redraws its whole screen twice per image.
  - FSEvents on the image's folder for reload. Rejected: the folder may be the home folder or `/tmp`, watched
    recursively; one `stat` per half second of one file is cheaper and also sees a file that appears later.
  - A separate floating window. Rejected: another window to manage and to lose behind the project window.
- *Consequences:*
  - The pane covers the right half of the terminal text while open; the terminal is never resized.
  - Reload resets the zoom to Fit (a new decode).
  - An open `NSMenu` cannot be rendered offscreen; the context menu's items are asserted by tests, not rendered.
  - Spec FR-TERM-100 (Partially until a live check on a real agent session), FR-TERM-101, FR-TERM-102.

## 2026-11-26 — G10: no engine change from the 8-hour soak; the soak stays an opt-in target (G10 Peer; Supervisor, PO full authority 2026-11-24)
- *Context:* G10 ran four streams (agent, fast log, full-screen TUI, long lines) into four Kite sessions for 8 h
  (`make soak-terminal`, `docs/slp/reports/G10.md`). Memory stayed flat at about 146 MiB from minute 30 to minute 392,
  then 149.7 MiB. Scrollback and restore records stayed within their caps. There were 9 main-thread gaps over 50 ms:
  one at the first frames, four during other sessions' builds, and four at a clamshell sleep of the Mac. Replaying
  each stream alone past its stall point gave no frame over 13 ms and no growth.
- *Decision:* No Kite code change. No cap or budget changed. The soak and its replay probe stay opt-in, outside
  `make test`, `make perf-terminal` and the gate.
- *Alternatives considered:* Tune the renderer or engine for the 50 to 141 ms gaps. Rejected: the replays show the
  content does not cause them. Put the soak in the gate. Rejected: it runs for hours and needs a quiet machine.
- *Consequences:* Rerun `make soak-terminal` before a release, or after engine, scrollback or restore changes. Run it
  with the lid open on power: a clamshell sleep shows up as a multi-second gap.

## 2026-11-24 — LC2 Phase 2: live run go
- **Who:** Supervisor (PO full authority 2026-11-24), recorded by the LC2 Lead.
- **Context:** LC2 Phase 1 ready (54 checks, stubs, dry-run OK); main 21cd1595 (POL2) fixes the Codex pill.
- **Decision:** run the full list on the renamed copy `com.kite.app.agentcheck` of a fresh `make release-build`, after
  the screen unlocks, under both heavy slots; a lock mid-run stops it, one re-wait.
- **Alternatives considered:** waiting for more app fixes first (rejected: the run is what finds them).
- **Consequences:** every FAIL becomes a defect item in `docs/slp/reports/LC2.md`.

## 2026-11-24 — LC2: Accessibility and Screen Recording granted to Kite.app
- **Who:** PO (grant), Supervisor (PO full authority 2026-11-24), recorded by the LC2 Lead.
- **Context:** the live-check harness runs in an agent shell hosted by `/Applications/Kite.app`; macOS attributes
  Accessibility and Screen Recording to that app. A stale TCC entry for a different Kite copy blocked two attempts.
- **Decision:** the PO granted both to `/Applications/Kite.app` on 2026-11-24 for LC2.
- **Alternatives considered:** a separate host app with its own grants (more setup); no live check (leaves live-only
  features unverified).
- **Consequences:** every process in a Kite terminal tab inherits these permissions. The Supervisor recommends the PO
  revoke both after LC2 finishes. A copy with Sparkle active reached the network once (see LC2.md); the harness must
  neutralise Sparkle before any rerun.

## 2026-11-24 — LC2 harness: copy's updater off, network stops the run, lock pause, focus wait
- **Who:** Supervisor (PO full authority 2026-11-24), recorded by the LC2 Lead.
- **Context:** run 20261124-1634: the copy's PID opened TCP 185.199.109.133:443 (Sparkle feed check); a screen lock
  aborted the run; the PO's Kite took focus during V1.soak; many checks were stale against today's UI.
- **Decision:** (1) Sparkle off in the copy only: Info.plist `SUEnableAutomaticChecks`/`SUAutomaticallyUpdate` = NO
  and the copy's own domain `com.kite.app.agentcheck` (Kite's updates setting off, both Sparkle keys NO) before every
  launch, read back or no launch; never `com.kite.app`; the real app's Sparkle (N1) unchanged. (2) Any internet
  socket of the copy's process tree stops the run (exit 4) naming host:port. (3) V1.updater checks "updater present,
  checks off". (4) `caffeinate -dimsu -w <harness pid>` for the whole run; a lock pauses (poll 30 s, max 2 h) and the
  check reruns. (5) Focus loss: wait for the copy (poll 5 s, max 10 min), else NOT RUN; never activate other apps.
  (6) Stale checks updated against today's source; B was a check geometry error, not an app defect.
- **Alternatives considered:** removing SUFeedURL from the copy (rejected: "updater present" would no longer be
  observable); aborting on lock (rejected: loses the run).
- **Consequences:** reruns can lengthen the run (V1.soak up to 35 min per try); writes go to the copy's domain only.

## 2026-11-26 — LC4: the live-check harness runs focus-safe by default
- **Who:** LC4 Peer (PO full authority 2026-11-24, via the Supervisor's LC4 brief).
- **Context:** the LC2 night run (2026-11-25 23:59) activated the copy at every launch; 55 of 56 FAILs and 55 of 56
  `terminate()` calls came from a copy whose main thread stopped answering right after a project window opened
  (Accessibility reads came back empty, the quit Apple event was never handled). Background launches of the same
  build answered in 25 of 26 probe runs (LC3, LC4). The PO also works on this Mac while runs go on.
- **Decision:** `kite-live-check run` takes `--mode focus-safe|classic`, default focus-safe: nothing is ever
  activated; launches and relaunches do not activate the copy; read-only checks (`CheckInputNeed`, today V1.updater)
  run in the background; a check that needs input starts only while the copy is frontmost (read fresh before the
  start and before every event) and is otherwise QUEUED, "waiting for focus"; the queue is polled every 5 s for at
  most 20 min after the first pass; a locked screen pauses every check; QUEUED lines exit 2. After every FAIL the
  harness asks the copy one AX question with a 2 s timeout and, when it goes unanswered, writes a 3 s `sample` of the
  copy into the evidence folder.
- **Alternatives considered:** keep activating the copy (rejected: takes the PO's focus and is the state in which the
  copy hung); send SIGTERM instead of `terminate()` (rejected as the fix: it hides the hang instead of recording it;
  cleanup already force-quits a copy that does not answer).
- **Consequences:** an unattended run reports most checks QUEUED until a person brings the copy to the front;
  `--mode classic` keeps LC2's behaviour for attended runs. The hang itself is an open app defect until a sample of a
  hung copy names its cause (see `docs/slp/reports/LC2.md`, "Focus-safe run").
