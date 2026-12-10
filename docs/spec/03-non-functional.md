# 03 — Non-functional requirements

Spec version 1.0 (Phase 1), 2026-10-29. Index: [README.md](README.md). Conventions as in
[02-functional.md](02-functional.md): each requirement has Statement, Rationale, Acceptance, Source and a
Verification hint. Tests are named `File.swift::function` (file names are unique in the repository). The status is
set only in [06-traceability.md](06-traceability.md).

| Area | Code | Count |
|---|---|---|
| Performance | `PERF` | 8 |
| Security and privacy | `SEC` | 11 |
| Reliability | `REL` | 8 |
| Accessibility | `A11Y` | 4 |
| UI appearance | `UI` | 4 |
| Compatibility and build | `COMP` | 5 |
| Maintainability | `MAINT` | 12 |
| Testing | `TEST` | 6 |
| **Total** | | **58** |

---

## PERF — Performance

### NFR-PERF-01 · Cold launch < 1 s
- **Statement:** Kite shall show a usable window less than 1 s after a cold launch on Apple Silicon.
- **Rationale:** `CLAUDE.md §7`.
- **Acceptance:** Measured from launch to the first usable window (welcome screen, or a restored project with its
  tree root listed), on Apple Silicon, cold, Release or Debug as stated: < 1 s. The login-shell environment is
  resolved in the background and is not part of this budget (FR-ENV-05).
- **Source:** `CLAUDE.md §7`.
- **Verification hint:** **Not yet measured.** No measurement exists in `docs/DECISIONS.md` or in the reports. It
  is a step 8 item and pending with the user.

### NFR-PERF-02 · Listing 50k entries
- **Statement:** Kite shall list a folder of 50 000 entries in under 1 s.
- **Rationale:** `CLAUDE.md §7` ("handles 50k files"); PROMPT acceptance ("~50k files keeps the UI responsive").
- **Acceptance:** `listsFiftyThousandEntries`, run alone with `KITE_PERF_TESTS=1`, under 1 s.
- **Source:** `CLAUDE.md §7`; PROMPT "Acceptance criteria"; DECISIONS 2026-10-29 "Step 5 FileSystemKit accepted".
- **Verification hint:** measurement. `DirectoryListerPerformanceTests.swift::listsFiftyThousandEntries` (opt-in,
  `KITE_PERF_TESTS=1 swift test --package-path Packages/FileSystemKit --filter DirectoryListerPerformanceTests`).
  Recorded results (Debug):
  - Supervisor: min 0.584 s, median 0.588 s, max 0.598 s (DECISIONS 2026-10-29 "Step 5");
  - Lead: 0.587 / 0.590 / 0.602 s (`docs/slp/reviews/05-filesystemkit.md`).

  The test is excluded from `make test`, because creating 50k files makes two watcher tests time out. The planned
  isolated `make perf` target **does not exist** in the `Makefile`.

### NFR-PERF-03 · File change → tree and git panel within ~1 s
- **Statement:** Kite shall show a file created, renamed or deleted from the terminal in both the tree and the git
  panel within about 1 s, without a full reload.
- **Rationale:** PROMPT "Acceptance criteria"; `CLAUDE.md §7` (debounced, affected subtrees only).
- **Acceptance:** Measured with real FSEvents and real git in a temporary repository: the time until both the tree
  and the git panel reflect the change is ≤ 1 s for create, rename and delete.
- **Source:** PROMPT "Acceptance criteria"; DECISIONS 2026-10-29 "Step 7b file tree + git panel accepted".
- **Verification hint:** `WorkspaceLiveUpdateTests.swift::createRenameDeleteShowInTreeAndGitWithinOneSecond`
  (asserts ≤ 1 s). Recorded medians:
  - Lead, 3 runs: create 297 ms, rename 301 ms, delete 316 ms; max 324 ms;
  - Supervisor: 268 / 308 / 285 ms (DECISIONS 2026-10-29 "Step 7b"; table in `docs/slp/reviews/07b-tree-git.md`).

  Visual timing in the running app: pending with the user.

### NFR-PERF-04 · Latency during bulk file creation
- **Statement:** Kite shall keep the file-change latency of NFR-PERF-03 near the ~1 s target during bulk file
  creation (for example `npm install`).
- **Rationale:** DECISIONS 2026-10-29 "Step 5": bulk creation can back up fseventsd and delay delivery by seconds.
- **Acceptance:** Measure the time from the end of a bulk operation until the tree and the git panel are up to date,
  in the running app. Record the number.
- **Source:** DECISIONS 2026-10-29 "Step 5 FileSystemKit accepted" ("Observed risk for step 8 to measure").
- **Verification hint:** **Not measured** (step 8 item).

### NFR-PERF-05 · Main thread never blocked
- **Statement:** Kite shall never block the main thread with process, git, file system or shell work.
- **Rationale:** `CLAUDE.md §3`: "Never block the main thread (no synchronous `Process.waitUntilExit()` on main)".
- **Acceptance:**
  1. There is no `waitUntilExit`, `DispatchSemaphore` or blocking wait in `App/` or `Packages/*/Sources` (grep:
     none found).
  2. Process exit is observed through `terminationHandler`, and pipes are drained on GCD threads
     (`FoundationProcessRunner`).
  3. Listing and file-info reads are `@concurrent`; the watcher is an actor.
  4. Terminal reaping runs on a background queue (`ChildProcessReaper`).
  5. The folder picker uses the non-modal `NSOpenPanel.begin`.
- **Source:** `CLAUDE.md §3`.
- **Verification hint:** code review (grep above; `docs/slp/reviews/02-processkit.md`, `05-filesystemkit.md`,
  `06-terminalkit.md`). No hang or main-thread measurement has been made.

### NFR-PERF-06 · Tree stays responsive with a large project
- **Statement:** Kite shall keep the UI responsive while it opens and browses a project of about 50k files.
- **Rationale:** PROMPT "Acceptance criteria": "Opening a folder with ~50k files keeps the UI responsive (tree loads
  lazily)".
- **Acceptance:** With a ~50k-file project open, scrolling, expanding folders and typing in the terminal show no
  visible stall. The tree lists one level per expand (FR-TREE-01) and renders a flat list of visible rows.
- **Source:** PROMPT "Acceptance criteria"; `CLAUDE.md §7`.
- **Verification hint:** manual. Not measured in the UI (`docs/slp/reports/07b-tree-git.md` "Not done").

### NFR-PERF-07 · Opening a 1 MB file in the editor < 200 ms
- **Statement:** Kite shall show a 1 MB source file in the editor, highlighted around the visible lines, in under
  200 ms.
- **Rationale:** Claude Code users open large generated files; the editor must feel instant (`CLAUDE.md §7` spirit).
- **Acceptance:** `EditorPerformanceTests` (opt-in, `make perf-editor`, Debug, offscreen window, 3 runs): every run
  of "open 1 MB" < 200 ms. The measured span is the EditorKit view: setting the text, layout and the first
  highlight; reading the file from disk (`FileManagerTextFileService`) and the view-model update are not in it.
- **Source:** Brief 15 (editor step).
- **Verification hint:** measurement. `EditorPerformanceTests.swift::opensAMegabyteSwiftFileWithinBudget`; numbers
  in `docs/slp/reports/15-editor.md` (rounds B–D).

### NFR-PERF-08 · Typing stays responsive in a 10k-line file
- **Statement:** A keystroke in a 10 000-line file shall be handled (edit + incremental re-highlight) with a median
  under 16 ms and a maximum under 50 ms.
- **Rationale:** One frame at 60 Hz; incremental highlighting (FR-EDIT-09).
- **Acceptance:** `EditorPerformanceTests` (opt-in): 200 keystrokes, 3 runs, median < 16 ms and max < 50 ms.
- **Source:** Brief 15 (editor step).
- **Verification hint:** measurement. `EditorPerformanceTests.swift::typingInATenThousandLineFileStaysResponsive`;
  numbers in `docs/slp/reports/15-editor.md`.

### NFR-PERF-09 · Opening a project never blocks the main thread
- **Statement:** Opening a project shall not hold the main thread longer than `Timing.projectOpenMainThreadBudget`
  (100 ms), even while starting the file watcher waits on the kernel for seconds (a Files & Folders consent prompt
  for Documents, Desktop or Downloads).
- **Rationale:** LC5/LC6: `FSEventStreamCreate` with `kFSEventStreamCreateFlagWatchRoot` opens the project folder and
  every parent; under a protected folder that `open()` waits for the user's consent, and Kite called it on the main
  thread, so the window beachballed (ADR 2026-11-26 "LC6").
- **Acceptance:** `FileWatcher.events(for:debounce:)` is `async`; `FSEventsFileWatcher` checks the root and creates
  and starts the stream on its own queue. With the watcher's start held back for 2 s, the longest main-actor stall
  stays within the budget, the tree loads and events arrive once the start returns, and `start()` returns when the
  stream ends.
- **Source:** Brief LC6 (Supervisor, 2026-11-26).
- **Verification hint:** test. `AppTests/WorkspaceBlockedWatchTests.swift`;
  `Packages/FileSystemKit/Tests/FileSystemKitTests/FSEventsWatcherBlockedStartTests.swift`. Live: open a project
  under Documents in a fresh copy (consent prompt shown, window responsive).

---

## SEC — Security and privacy

### NFR-SEC-01 · No network calls
- **Statement:** The Kite app shall make no network calls, except Sparkle's update check (DECISIONS N1): the release
  feed and the update download only, in a Release build with a feed and a public key (FR-SET-24).
- **Rationale:** `CLAUDE.md §6`.
- **Acceptance:** `App/` and `Packages/*/Sources` contain no networking API (`URLSession`, sockets, `http(s)://`
  literals). The only network use in the repository is the developer-time `make audit` (`curl` to OSV,
  `git ls-remote`), which is not part of the app. The only dependency is Sparkle, for the updater only
  (see NFR-SEC-09). The feed URL is a build setting in `project.yml`, never a Swift literal.
- **Source:** `CLAUDE.md §6`; `Makefile` comment on `audit`.
- **Verification hint:** code review (grep `URLSession|http` over the sources: no hits in Swift sources). Terminal
  link clicks: see NFR-SEC-10.

### NFR-SEC-02 · No telemetry
- **Statement:** Kite shall collect and send no telemetry or analytics.
- **Rationale:** `CLAUDE.md §6`.
- **Acceptance:** There is no analytics or telemetry code or dependency; logging goes only to the local unified log
  (`os.Logger`).
- **Source:** `CLAUDE.md §6`.
- **Verification hint:** code review (dependency list: Sparkle only; `scripts/app-package-pins.resolved`).

### NFR-SEC-03 · No reading of secrets
- **Statement:** Kite shall not read `~/.ssh`, keychains or `.env` files, except when the user opens them in the
  editor (the editor is a user scope addition after `PROMPT-phase1.md`: ADR
  [0025](../decisions/0025-text-file-service.md), `docs/DECISIONS.md` 2026-10-30 "Scope added by the user"; it
  reads only the file the user selects).
- **Rationale:** `CLAUDE.md §6`.
- **Acceptance:** In Phase 1, Kite reads no file contents at all:
  - the tree lists names and attributes only;
  - file details read attributes only (size, modification date, kind);
  - git and `check-ignore` read the repository.

  No code references `.ssh`, `Keychain` / `SecItem` or `.env`, except the exclusion rule below.

  Since Find in Files (steps 19 and 24) the only readers of file contents are the editor (the file the user opens)
  and Find in Files, which never reads `.env*`, `.ssh/**` or keychain files, whatever its toggles and even when the
  file is open in the editor: one rule, `ProjectPathRules.isSensitive` (CoreKit); `git grep` gets exclude pathspecs
  built from it, the folder walk skips such files before reading them (Supervisor decision 2026-10-30, strictest
  option of review 24 R3). Quick Open lists names only and reads no contents.
- **Source:** `CLAUDE.md §6`.
- **Verification hint:** code review (`FileManagerDirectoryLister.swift`, `FileManagerFileInfoProvider.swift`; grep
  for `ssh`, `SecItem`, `.env`: only `ProjectPathRules.sensitiveNamePatterns`); `SensitivePathRuleTests.swift` (all);
  `GitGrepSearchBoundsTests.swift::secretsAreNeverSearchedAndHiddenFilesFollowTheToggle`,
  `::gitItselfExcludesSecretsAndHiddenPaths`, `::aRootInsideASSHFolderFindsNothingWithoutRunningGit`;
  `FileManagerContentSearcherTests.swift::secretsAreNeverSearchedAndHiddenFilesOnlyWithTheToggle`,
  `::rootInsideASSHFolderFindsNothing`.

### NFR-SEC-04 · OSC 52 clipboard
- **Statement:** Kite shall never let a program in the terminal read or write the system clipboard through OSC 52.
  Writes are always blocked; there is no opt-in.
- **Rationale:** a program could read or replace the clipboard without a user action (DECISIONS 2026-10-29
  "Step 6"); ADR 0032 removed the former `.allow` write path.
- **Acceptance:** (1) A read request sends nothing back. (2) A write is never forwarded and never changes the system
  pasteboard (`changeCount` unchanged). (3) Only a debug log line without content or length is written. Programs that
  copy through OSC 52 do not reach the clipboard (accepted limitation).
- **Source:** DECISIONS 2026-10-29 "Step 6 TerminalKit accepted"; DECISIONS 2026-11-04 (own terminal security
  defaults); ADR 0032.
- **Verification hint:** `KiteSessionClipboardTests.swift::oscFiftyTwoNeverReachesThePasteboardAndTheReadGetsNoReply`;
  `ClipboardTests.swift` (TerminalCore: `writeIsDeniedByDefault`, `readIsNeverAnswered`). Criterion (3): code review
  of `KiteTerminalSession`'s clipboard handling.

### NFR-SEC-05 · Title reports never echo the title (CVE-2022-23465)
- **Statement:** Kite's terminal shall never send the window title back to the program (CSI 20t / 21t).
- **Rationale:** CVE-2022-23465 / GHSA-jq43-q8mx-r7mq: a title-reporting escape leads to command injection.
- **Acceptance:** After a title is set, `CSI 20 t` / `CSI 21 t` send nothing back.
- **Source:** DECISIONS 2026-10-29 "Step 6 TerminalKit accepted"; `docs/spec/terminal-emulator.md` TE-SEC-05.
- **Verification hint:** `ReplySecurityTests.swift` (TerminalCore); `TitleSecretReplyTests.swift`.

### NFR-SEC-06 · Git stderr policy
- **Statement:** Kite shall never log, store in an error, or show git's stderr. Stderr is only inspected to detect
  "not a git repository".
- **Rationale:** Stderr can contain paths, remote URLs with credentials, or hook output (DECISIONS 2026-10-29
  "Step 4").
- **Acceptance:** (1) `GitError` has no stderr payload. (2) `GitFailureClassifier` is the only reader of stderr.
  (3) `GitCommandRunner` logs only the subcommand name and the exit status.
- **Source:** DECISIONS 2026-10-29 "Step 3 GitKit parser accepted", "Step 4 GitKit service accepted".
- **Verification hint:** code review (`Packages/GitKit/Sources/GitKit/GitFailureClassifier.swift`, `GitCommandRunner.swift`;
  `docs/slp/reviews/04-gitkit-service.md`); `GitErrorLocalizationTests.swift::parseFailedDoesNotExposeDetail`.

### NFR-SEC-07 · Environment never logged
- **Statement:** Kite shall never log environment variable names or values, or the shell's output.
- **Rationale:** `CLAUDE.md §6`.
- **Acceptance:** The fallback warning contains only the shell path and the reason (`LoginShellEnvironmentProvider`).
  The git and terminal environments are never logged (`GitEnvironment`, `TerminalEnvironmentBuilder` doc comments).
- **Source:** `CLAUDE.md §6`; DECISIONS 2026-10-29 "Step 2 ProcessKit accepted".
- **Verification hint:** code review (grep `logger.` in `Packages/ProcessKit/Sources`, `Packages/GitKit/Sources`,
  `Packages/TerminalKit/Sources`; `docs/slp/reviews/02-processkit.md`). No test asserts log contents.

### NFR-SEC-08 · File contents never logged; paths private
- **Statement:** Kite shall never log file contents or secrets. File paths in log messages use `privacy: .private`.
- **Rationale:** `CLAUDE.md §6`.
- **Acceptance:** Every `logger` call that interpolates a path uses `.private`, or no privacy argument at all (which
  is private for dynamic strings in `os.Logger`). Only key names, subcommand names,
  counts, durations and statuses are `.public`. Settings values are never logged.
- **Source:** `CLAUDE.md §6`; `App/Settings/UserDefaultsSettingsStore.swift` doc comment.
- **Verification hint:** code review (grep `privacy:` in `App/` and `Packages/*/Sources`).

### NFR-SEC-09 · Pinned, verified dependency
- **Statement:** Kite shall depend only on Sparkle 2.9.1 (the updater, DECISIONS N1), exact version in
  `project.yml`, revision `066e75a8b3e99962685d6a90cdd5293ebffd9261` locked in `scripts/app-package-pins.resolved`;
  the kits have no remote dependency (TE-MIG-05, 2026-12-04). Every `make build` and `make test` verifies the pin, and
  `make audit` re-checks the tag and the known advisories.
- **Rationale:** `CLAUDE.md §2` (dependencies need approval, exact versions). A tag can be moved; a commit SHA cannot.
- **Acceptance:**
  1. `make verify-pins` compares Xcode's checkout (`workspace-state.json`) with `scripts/app-package-pins.resolved`.
     A different revision or an unexpected package fails the build; so does a lockfile written into a kit.
  2. `make audit` checks that Sparkle's tag still points at the SHA, and that OSV reports no advisories for it.
  3. Sparkle changes only through its version in `project.yml` and its revision in the app lockfile.
- **Source:** `CLAUDE.md §2`; DECISIONS N1; ADR 0003; dated decision 2026-12-04 (TE-MIG-05).
- **Verification hint:** `Makefile` targets `verify-pins` and `audit`; `scripts/verify-pins.py`.

### NFR-SEC-10 · Terminal link clicks
- **Statement:** Kite shall open a link from the terminal only on a ⌘-click, and only an `http` / `https` URL in the
  browser; a local file (`file` link or `path:line[:col]`, FR-TERM-26) is only opened in Kite's editor or revealed in
  Finder, never launched.
- **Rationale:** DECISIONS 2026-10-29 "Step 6" (review link clicks in step 8); DECISIONS 2026-11-04 (links open only
  on ⌘-click). A terminal that opens any scheme with `NSWorkspace`, or an explicit (OSC 8) link on a plain click,
  would let a program launch apps.
- **Acceptance:** (1) The terminal view never opens a link itself. (2) A link opens only when
  the current event is a left mouse-up with ⌘ (a plain click, another event or no event opens nothing). (3) Only
  `http` / `https` (case-insensitive) with a non-empty host, at most `TerminalKitLimits.maxLinkLength` UTF-8 bytes,
  without whitespace or control characters go to the browser; `javascript:`, `data:`, `x-apple…`, `ssh:`, `mailto:`
  and app schemes are ignored. Since step 49 (FR-TERM-26) a `file:` link to this Mac is routed
  (`TerminalLinkRouting`: editor inside the project, Finder outside) and a `path:line[:col]` goes the same way after
  resolution; neither is ever passed to `NSWorkspace.open`. (4) Ignored links are logged by reason only, never by URL
  or path.
- **Source:** DECISIONS 2026-10-29 "Step 6 TerminalKit accepted", "Step 7c terminal UI accepted"; DECISIONS
  2026-11-04; ADR 0032.
- **Verification hint:** `TerminalLinkPolicyTests.swift` (all); `GridLinkClickTests.swift` (all);
  `GridPathLinkTests.swift` (all, step 49). Criterion (4): code review of `WorkspaceTerminalLinkHandler`.

### NFR-SEC-11 · Terminal titles sanitized
- **Statement:** Kite shall remove control characters and bidirectional controls from terminal titles (OSC 0 / 2)
  and cap their length before showing them.
- **Rationale:** DECISIONS 2026-11-04 (titles sanitized). A title can otherwise carry escape bytes, right-to-left
  overrides that disguise text, or unbounded length into the tab strip.
- **Acceptance:** (1) Every scalar of general category Control (C0, DEL, C1) and U+061C, U+200E, U+200F,
  U+202A–U+202E, U+2066–U+2069 is removed. (2) The result is capped at `TerminalKitLimits.maxTitleLength` characters
  without splitting a grapheme cluster. (3) Printable Unicode (emoji, Vietnamese, CJK) is kept. (4) A title that is
  empty after sanitizing leaves the current title unchanged.
- **Source:** DECISIONS 2026-11-04; ADR 0032.
- **Verification hint:** `TerminalTitleSanitizerTests.swift` (all); `TerminalDelegateProxyTitleTests.swift` (all);
  `TerminalTitleSequenceTests.swift` (all).

---

## REL — Reliability

### NFR-REL-01 · Every external process has a timeout
- **Statement:** Kite shall run every external process with a named timeout, and terminate it when the timeout
  passes:
  - login-shell capture: `ProcessKitTiming.loginShellEnvironmentTimeout` = 10 s;
  - `git status`: `GitKitTiming.statusTimeout` = 30 s;
  - `git rev-parse`: `repositoryProbeTimeout` = 10 s;
  - each `git check-ignore` batch: `checkIgnoreTimeout` = 30 s.
- **Rationale:** `CLAUDE.md §4` (named durations); slow rc files or huge repositories must not hang Kite.
- **Acceptance:** A process that outlives its timeout is terminated, and `ProcessError.timedOut` is thrown (wrapped
  as `GitError.processFailed` for git).
- **Source:** `CLAUDE.md §4`; DECISIONS 2026-10-29 "Step 2 ProcessKit accepted".
- **Verification hint:** `FoundationProcessRunnerTerminationTests.swift::timeoutTerminatesChildAndThrowsTimedOut`;
  `LoginShellEnvironmentProviderTests.swift::timeoutFallsBack`; `GitServiceFailureTests.swift::statusTimeoutAfterSuccessfulProbeIsWrapped`.

### NFR-REL-02 · SIGTERM, then SIGKILL after a grace period
- **Statement:** When Kite stops a process (timeout, cancellation, terminal close), it shall send SIGTERM, and
  SIGKILL after 2 s if the process is still running (`ProcessKitTiming.terminationGracePeriod`,
  `TerminalKitTiming.terminationGracePeriod`).
- **Rationale:** A child that ignores SIGTERM must not live on.
- **Acceptance:** A child that ignores SIGTERM is killed after the grace period. Known limitation: the signal goes to
  the PID, not the process group, so a grandchild can outlive a timeout (DECISIONS 2026-10-29 "Step 2", "Step 6").
- **Source:** DECISIONS 2026-10-29 "Step 2 ProcessKit accepted", "Step 6 TerminalKit accepted".
- **Verification hint:** `FoundationProcessRunnerTerminationTests.swift::childIgnoringSigtermIsKilledAfterGracePeriod`;
  `PseudoTerminalExitTests.swift::deinitWithoutTerminateKillsAndReaps`.

### NFR-REL-03 · Cancellation stops the child
- **Statement:** When the calling task is cancelled, Kite shall terminate the child process and throw
  `ProcessError.cancelled` promptly, even if a grandchild holds the output pipe.
- **Rationale:** Work for a closed workspace must not continue.
- **Acceptance:** (1) Cancelling terminates the child. (2) An already-cancelled task throws without waiting. (3) A
  grandchild holding the pipe does not delay the result past the timeout or the cancellation.
- **Source:** as built (`Packages/ProcessKit/Sources/ProcessKit/FoundationProcessRunner.swift`); `docs/slp/reports/02-processkit.md`.
- **Verification hint:** `FoundationProcessRunnerTerminationTests.swift::cancellingTaskTerminatesChildAndThrowsCancelled`,
  `::alreadyCancelledTaskThrowsCancelledWithoutWaiting`; `FoundationProcessRunnerDrainTests.swift::grandchildHoldingPipeCancellationThrowsCancelledPromptly`,
  `::grandchildHoldingPipeThrowsTimedOutWithinTimeout`.

### NFR-REL-04 · No pipe deadlocks
- **Statement:** Kite shall never deadlock on large stdout, stderr or stdin data.
- **Rationale:** `git status` output and `check-ignore` input can be large.
- **Acceptance:** (1) Large output on both streams returns. (2) Large stdin with large stdout returns. (3) A child
  that exits without reading its stdin, or reads only part of it, returns normally. (4) A child that never reads
  and never exits times out. (5) `nil` stdin is the null device.
- **Source:** DECISIONS 2026-10-29 "Build gates under GNU Make 3.81" (stdin added to `ProcessRunner`).
- **Verification hint:** `FoundationProcessRunnerTests.swift::largeOutputOnBothStreamsDoesNotDeadlock`;
  `FoundationProcessRunnerStandardInputTests.swift::largeStdinAndLargeStdoutDoNotDeadlock`,
  `::childExitingWithoutReadingLargeStdinReturnsNormally`, `::childReadingPartOfLargeStdinReturnsNormally`,
  `::childNeverReadingNorExitingTimesOutWithoutHanging`, `::nilStdinIsTheNullDevice`.

### NFR-REL-05 · Terminal processes are reaped
- **Statement:** Kite shall reap every terminal shell process (no zombies), including sessions released without
  `terminate()`. Released sessions are killed and reaped off the main thread.
- **Rationale:** a terminated session cancels its own exit monitor, so nobody else would call `waitpid`
  (`ChildProcessReaper` doc comment); DECISIONS 2026-10-29 "Step 6".
- **Acceptance:** (1) `terminate()` ends, reaps and notifies once. (2) A dropped running session is deallocated and
  its shell reaped. (3) A naturally exited session has nothing left to clean up. (4) A terminated session hands its
  PID to the reaper.
- **Source:** DECISIONS 2026-10-29 "Step 6 TerminalKit accepted".
- **Verification hint:** `KiteSessionExitTests.swift::terminateEndsARunningCommandOnceAndReapsTheShell`;
  `PseudoTerminalExitTests.swift::exitRaceTerminateVsNaturalExitReapsOnce`, `::deinitWithoutTerminateKillsAndReaps`.

### NFR-REL-06 · Terminate on tab close
- **Statement:** Kite shall call `terminate()` on a tab's session when the tab closes, when the tab restarts, and on
  workspace teardown, so the exit is reported.
- **Rationale:** DECISIONS 2026-10-29 "Step 6": "7c must still call `terminate()` when a tab closes".
- **Acceptance:** (1) Closing a tab terminates its session exactly once. (2) Teardown terminates every session. (3)
  Restart terminates the old session before starting a new one.
- **Source:** DECISIONS 2026-10-29 "Step 6 TerminalKit accepted".
- **Verification hint:** `TerminalTabsViewModelTests.swift::closeTerminatesOnceAndSelectsNeighbour`;
  `TerminalTabsLifecycleTests.swift::teardownTerminatesEverySession`, `::restartKeepsTabSlotAndStartsNewSession`.
  No test asserts that the old session is terminated on Restart (acceptance 3; code: `TerminalTabsViewModel.swift`).

### NFR-REL-07 · The watcher is released
- **Statement:** Kite shall stop and release the FSEvents stream when its consumer is cancelled or the stream is
  dropped.
- **Rationale:** No leaked streams after a workspace closes.
- **Acceptance:** The lifecycle hook records started → stopped → deallocated in both cases.
- **Source:** `docs/slp/reviews/05-filesystemkit.md` ("Cleanup is verified by a real observable").
- **Verification hint:** `FSEventsFileWatcherTests.swift::cancellingConsumerStopsAndReleasesStream`,
  `::droppingStreamStopsAndReleasesStream`.

### NFR-REL-08 · Stale results are never applied
- **Statement:** Kite shall apply only the newest result of overlapping asynchronous reads: a folder's listing, the
  selected item's details, and recents availability.
- **Rationale:** A slow, older read must not overwrite newer state.
- **Acceptance:** (1) A listing is applied only if its generation is the newest for that folder and the folder is
  still wanted. (2) File details are applied only for the current selection. (3) The availability check is
  discarded if the recents changed meanwhile.
- **Source:** as built (`App/ViewModels/Files/FileTreeViewModel.swift`, `FileDetailViewModel.swift`, `ProjectPickerViewModel.swift`).
- **Verification hint:** code review of these files. No dedicated race test was found.

---

## A11Y — Accessibility

`CLAUDE.md` has no explicit accessibility rule. These requirements describe what is built.

### NFR-A11Y-01 · Labels for icon-only controls
- **Statement:** Kite shall give every icon-only control an accessibility label and a help tooltip: banner
  dismiss, new terminal tab, close terminal tab, fallback-notice dismiss, tree options, and the tree disclosure
  chevron (label only).
- **Rationale:** VoiceOver users must be able to identify every control.
- **Acceptance:** Each control has `.accessibilityLabel` (localized), and `.help` where listed.
- **Source:** as built (`App/Views/Shared/Notices/ErrorBannerView.swift`, `TerminalTabBarView.swift`, `TerminalTabButton.swift`,
  `TerminalFallbackNoticeView.swift`, `FileTreeOptionsBar.swift`, `FileTreeRowView.swift`).
- **Verification hint:** code review (grep `accessibilityLabel`, `.help(`). The tree options menu uses a
  `Label` with an icon-only style plus `.help`, but no explicit `.accessibilityLabel`.

### NFR-A11Y-02 · Decorative and hidden content
- **Statement:** Kite shall hide decorative icons from accessibility, and hide non-selected terminal tabs (which
  stay alive but invisible).
- **Rationale:** Avoid noise and invisible content for VoiceOver.
- **Acceptance:** Decorative images use `.accessibilityHidden(true)`; non-selected tab content uses
  `.accessibilityHidden(!isSelected)`.
- **Source:** as built (`App/Views/Terminal/TerminalPanelView.swift`, `ErrorBannerView.swift`, `WelcomeView.swift`,
  `FileDetailView.swift`, `FileTreeRowView.swift`, `TerminalFallbackNoticeView.swift`).
- **Verification hint:** code review.

### NFR-A11Y-03 · Terminal tab buttons
- **Statement:** Kite shall expose each terminal tab as one accessible button with a selected trait, a default
  action that selects it, and a named "Close Tab" action.
- **Rationale:** Tabs must be operable without a pointer.
- **Acceptance:** `TerminalTabButton` combines its children, adds `.isButton` (+ `.isSelected`), and has the two
  actions.
- **Source:** as built (`App/Views/Terminal/TabStrip/TerminalTabButton.swift`).
- **Verification hint:** code review.

### NFR-A11Y-04 · VoiceOver walk-through
- **Statement:** Kite shall be usable with VoiceOver for the Phase 1 flows (open a folder, browse the tree, read
  the changes, use the terminal tabs).
- **Rationale:** Native macOS app quality.
- **Acceptance:** A manual VoiceOver pass over these flows finds no unlabeled or unreachable control.
- **Source:** as built (no `CLAUDE.md` rule).
- **Verification hint:** manual. Never done.

---

## UI — Appearance

### NFR-UI-01 · Light and dark mode with semantic colours
- **Statement:** Kite shall work in light and dark mode, using only semantic system colours and materials.
- **Rationale:** `CLAUDE.md §4` (colours), `§11` (Definition of Done: "Works in light and dark mode").
- **Acceptance:**
  1. Colours come only from `.secondary`, `.bar`, `.regularMaterial`, and
     `Color(nsColor:)` with `.windowBackgroundColor`, `.textBackgroundColor`, `.separatorColor`, `.systemRed` or
     `.systemOrange`.
  2. There are no RGB or hex literals.
  3. The only asset catalog content is the app icon.
  4. A visual check in both appearances shows every screen readable.
- **Source:** `CLAUDE.md §4`, `§11`.
- **Verification hint:** code review (grep `Color(`, `foregroundStyle`, `.background(` in `App/Views`). Visual
  light/dark check: manual (pending with the user, `docs/slp/reviews/07a-app-shell.md`). The redesign in progress
  (`design/kite-ui.pen`) is not part of this spec.

### NFR-UI-02 · Named layout constants
- **Statement:** Kite shall take every size, spacing, padding, opacity and holding priority from `enum Layout`,
  every duration from `enum Timing` (or the kit's `…Timing`), and every limit from `enum Limits` (or `GitKitLimits`).
  No numbers are written inline.
- **Rationale:** `CLAUDE.md §4` ("Magic numbers").
- **Acceptance:** The constant enums exist:
  - `App/Constants/Layout.swift`, `Timing.swift`, `Limits.swift`;
  - `ProcessKitTiming`, `GitKitTiming`, `GitKitLimits`, `FileSystemTiming`, `TerminalKitTiming`,
    `TerminalKitDefaults`.

  The views use them.
- **Source:** `CLAUDE.md §4`; PROMPT "Acceptance criteria" ("No hardcoded paths, strings, colors, or magic numbers").
- **Verification hint:** code review (step reviews 02–07c "Checked and fine"). No automated check exists.

### NFR-UI-03 · SF Symbol names in one place
- **Statement:** Kite shall reference SF Symbols only through `enum SymbolName`.
- **Rationale:** `CLAUDE.md §4` spirit (no scattered literals).
- **Acceptance:** Every `Image(systemName:)` in `App/Views` uses `SymbolName.*`. `SymbolName.sidebar` is unused
  (see FR-L10N-04).
- **Source:** as built (`App/Constants/SymbolName.swift`).
- **Verification hint:** code review (grep `systemName:`).

### NFR-UI-04 · Editor text contrast in every theme
- **Statement:** Every editor text colour (each syntax role, the plain foreground, line numbers and the current line
  number) shall reach WCAG AA (4.5:1; High Contrast 7:1) on the editor background, on the current-line band, on the
  selection and on the gutter, and the insertion point 3:1 on the background and the current-line band, in all six
  app themes, light and dark.
- **Rationale:** Readability; the editor follows the app theme (FR-EDIT-12). The threshold is never lowered: the
  editor has its own solved tokens (`Syntax*`, `EditorSelection`, ADR 0029).
- **Acceptance:** `EditorContrastPairs` over `ContrastScope.all` (6 themes × 2 appearances, 40 text pairs + 2
  insertion-point pairs each): every text ratio ≥ 4.5 (High Contrast ≥ 7.0), every insertion-point ratio ≥ 3.0;
  `themes.py` prints `FAILS: 0`.
- **Source:** Brief 15 round D; ADR 0024.
- **Verification hint:** `EditorPaletteTests.swift::everyEditorTextPairMeetsItsThresholdInEveryThemeLightAndDark`,
  `::insertionPointMeetsNonTextContrastInEveryThemeLightAndDark`; table `ed-contrast-table.md`
  (`::writeMeasuredTable`, opt-in); minima per theme in report 27.

---

## COMP — Compatibility and build

### NFR-COMP-01 · macOS 14+
- **Statement:** Kite shall run on macOS 14.0 and later.
- **Rationale:** `CLAUDE.md §2`.
- **Acceptance:** (1) `project.yml` sets `deploymentTarget macOS: "14.0"`, and every `Package.swift` sets
  `platforms: [.macOS(.v14)]`. (2) The app runs on a macOS 14 machine.
- **Source:** `CLAUDE.md §2`.
- **Verification hint:** code review of `project.yml` and `Packages/*/Package.swift`. **Never run on macOS 14.** The
  verification machine was macOS 27.0.1 (`docs/slp/STATE.md`).

### NFR-COMP-02 · Swift 6, strict concurrency complete
- **Statement:** Kite shall build in the Swift 6 language mode with complete strict concurrency checking.
- **Rationale:** `CLAUDE.md §2`.
- **Acceptance:** (1) `project.yml`: `SWIFT_VERSION: "6.0"`, `SWIFT_STRICT_CONCURRENCY: complete`. (2) Packages:
  `swift-tools-version: 6.2`, `swiftLanguageModes: [.v6]`. (3) `@unchecked Sendable` is used once, with its
  justification (`UserDefaultsSettingsStore`).
- **Source:** `CLAUDE.md §2`; DECISIONS 2026-10-28 "Project structure".
- **Verification hint:** code review of `project.yml` and `Packages/*/Package.swift`; `make build` passes.

### NFR-COMP-03 · Zero-warning gate
- **Statement:** Kite's `make build` and `make test` shall fail on any `warning:` line that is not in
  `scripts/allowed-warnings.txt`, and shall propagate the build or test command's exit status.
- **Rationale:** `CLAUDE.md §9.2` ("warnings are treated as errors"), `§11`.
- **Acceptance:**
  1. Compiler warnings are errors: `SWIFT_TREAT_WARNINGS_AS_ERRORS`, `GCC_TREAT_WARNINGS_AS_ERRORS` and
     `.treatAllWarnings(as: .error)`.
  2. `scripts/check-warnings.sh` fails closed when the log or the allowlist is missing.
  3. Only the approved line (`appintentsmetadataprocessor`) is allowed.
  4. `make test-gates` proves that failing commands, failing tests and unapproved warnings fail the targets.
- **Source:** `CLAUDE.md §9.2`, `§11`; DECISIONS 2026-10-28 "Known non-diagnostic build output", 2026-10-29
  "Build gates under GNU Make 3.81".
- **Verification hint:** `make test-gates` (`scripts/test-make-gates.sh`); review `docs/slp/reviews/fix-make-gates.md`.
  Known limitation: only GNU Make 3.81 was tested.

### NFR-COMP-04 · Builds and tests from a clean clone
- **Statement:** Kite shall pass `make generate && make build && make test` from a clean clone with zero
  unapproved warnings.
- **Rationale:** PROMPT "Acceptance criteria", first item.
- **Acceptance:** The three commands exit 0. Prerequisites: Xcode with the Metal Toolchain component, and
  `brew install xcodegen swiftformat`.
- **Source:** PROMPT "Acceptance criteria"; `docs/slp/STATE.md` "Prerequisites".
- **Verification hint:** review: DECISIONS 2026-10-29 "Step 7c": a Supervisor clean rebuild on main, 377 tests
  pass (App 137, CoreKit 34, ProcessKit 55, GitKit 79, FileSystemKit 35, TerminalKit 37).

### NFR-COMP-06 · Tests never take the front
- **Statement:** `make test` and the local gate shall never make a test host (Kite.app run by xcodebuild, or a package
  test process) the active app, and shall show no test window on any screen of the person's Mac.
- **Rationale:** PO 2026-12-09 (brief TESTFOCUS): running the tests brought the app to the front over the PO's apps.
- **Acceptance:** the test host is an accessory app from `applicationWillFinishLaunching` on
  (`AppActivator.keepTestHostInBackground`); `make test` puts every test window wholly off screen
  (`TEST_HOST_SCREEN=offscreen`); a test that needs the active app carries `.hostedOnly` and runs only on the
  GitHub-hosted gate, which names it. `scripts/check-test-focus.sh` (in `scripts/gate.sh`, report-only) counts 0
  samples with a test host in front during the blocking step.
- **Source:** ADR 2026-12-09-tests-never-take-the-front.
- **Verification hint:** `AppTests/AppActivatorTests.swift`: `theTestHostRunsInTheBackground`; the gate summary's
  `test-focus` and `hosted-only` lines.

### NFR-COMP-05 · Generated project
- **Statement:** Kite's Xcode project shall be generated by XcodeGen from `project.yml`; `project.pbxproj` is never
  edited by hand.
- **Rationale:** `CLAUDE.md §2`.
- **Acceptance:** `make generate` runs `xcodegen generate`. The project is not committed by hand (`make clean`
  removes it).
- **Source:** `CLAUDE.md §2`, `§10`.
- **Verification hint:** code review (`Makefile`, git history).

---

## MAINT — Maintainability

### NFR-MAINT-01 · Service protocols in CoreKit
- **Statement:** Kite shall define every service as a protocol in CoreKit and implement it in its kit.
- **Rationale:** `CLAUDE.md §3`.
- **Acceptance:**
  1. CoreKit declares `ProcessRunner`, `ShellEnvironmentProvider`, `ExecutableLocating`, `GitService`,
     `IgnoreChecking`, `DirectoryListing`, `FileWatcher`, `TerminalSessionProvider`, `TerminalSession` and
     `SettingsStore`.
  2. Three App-level service protocols live in `App/Services/` instead: `FolderPicking`, `FolderValidating` and
     `FileInfoProviding`. They are not in CoreKit.
- **Source:** `CLAUDE.md §3`.
- **Verification hint:** code review (`Packages/CoreKit/Sources/CoreKit/`, `App/Services/`). The App-level protocols
  contradict the literal rule; see [06-traceability.md](06-traceability.md).

### NFR-MAINT-02 · Dependency injection, one composition root, no singletons
- **Statement:** Kite shall inject dependencies through initializers and wire everything in `App/Composition/AppEnvironment.swift`.
  There are no singletons, no `static shared`, and no global mutable state.
- **Rationale:** `CLAUDE.md §3`.
- **Acceptance:** (1) The forbidden-pattern grep finds no `static (let|var) shared`. (2) `UserDefaults.standard`
  appears only in `AppEnvironment` (justified there). (3) Every service is built in `AppEnvironment`.
- **Source:** `CLAUDE.md §3`; `docs/slp/README.md` (forbidden-pattern grep).
- **Verification hint:** forbidden-pattern grep (2026-10-29, this spec: one hit, `App/Composition/AppEnvironment.swift:74`
  `UserDefaults.standard`, justified); `docs/slp/reviews/07a-app-shell.md` "Checked and fine".

### NFR-MAINT-03 · Dependency direction
- **Statement:** Kite's modules shall depend only in the direction App → kits → CoreKit. Kits do not depend on each
  other.
- **Rationale:** `CLAUDE.md §2`.
- **Acceptance:** Each kit's `Package.swift` target depends only on `CoreKit`. The
  only cross-kit dependency is test-only: `GitKitTests` → `ProcessKit` (DECISIONS 2026-10-29 "Build gates …",
  step 4 note).
- **Source:** `CLAUDE.md §2`.
- **Verification hint:** code review of `Packages/*/Package.swift`.

### NFR-MAINT-04 · View models and views
- **Statement:** Kite's view models shall be `@MainActor @Observable final class`. Views shall contain no business
  logic and no process, git or file calls.
- **Rationale:** `CLAUDE.md §3`.
- **Acceptance:** Every type in `App/ViewModels/` matches; views call only view-model methods.
- **Source:** `CLAUDE.md §3`.
- **Verification hint:** code review (`docs/slp/reviews/07a-app-shell.md` "Checked and fine"; grep `@MainActor` /
  `@Observable` in `App/ViewModels/`).

### NFR-MAINT-05 · I/O services are concurrency-safe
- **Statement:** Kite's I/O services shall be `actor`s or `Sendable` types using `async`/`await`.
- **Rationale:** `CLAUDE.md §3`.
- **Acceptance:**
  1. `FoundationProcessRunner`, `LoginShellEnvironmentProvider`, `PathExecutableLocator`, `CLIGitService`,
     `CLIIgnoreChecker`, `FileManagerDirectoryLister` and `FSEventsFileWatcher` are `Sendable` structs (their
     protocols require `Sendable`).
  2. `WatchSession` is an actor.
  3. Terminal sessions are `@MainActor` (they own an `NSView`).
- **Source:** `CLAUDE.md §3`.
- **Verification hint:** code review; `make build` under strict concurrency.

### NFR-MAINT-06 · Size limits and one type per file
- **Statement:** Kite's source files shall hold one type each, have at most about 300 lines, and contain functions
  of at most about 40 lines.
- **Rationale:** `CLAUDE.md §3`.
- **Acceptance:**
  1. Largest Swift file: `App/ViewModels/Files/FileTreeViewModel.swift`, 228 lines (`wc -l`, this spec).
  2. A brace-counting script over `App/` and `Packages/*/Sources` found no function or init longer than 40 lines
     (heuristic, 2026-10-29).
  3. Some files add small extensions or private helper types next to their main type (for example
     `GitStatus+Groups.swift`, `TerminalTabsFocusedValueKey.swift`). This has not been audited file by file.
- **Source:** `CLAUDE.md §3`.
- **Verification hint:** measurement (`wc -l`, the script) and code review. The one-type-per-file audit is pending.

### NFR-MAINT-07 · Forbidden patterns
- **Statement:** Outside tests, Kite's code shall contain no `!` force unwrap, `try!`, `as!`, `fatalError` (except
  documented unreachable code), `print`, hardcoded `/Users/`, `/opt/homebrew` or `/usr/local` paths, and no `try?`
  without a comment.
- **Rationale:** `CLAUDE.md §4`, `§6`.
- **Acceptance:** The forbidden-pattern grep from `docs/slp/README.md` has no unjustified hit, and `try?` has no hit
  in `App/` or `Packages/*/Sources`.
- **Source:** `CLAUDE.md §4`, `§6`; `docs/slp/README.md`.
- **Verification hint:** grep (run 2026-10-29: one justified hit, `UserDefaults.standard`). Force unwrap `!` is not
  covered by that grep; the step reviews checked it by reading.

### NFR-MAINT-08 · Logging
- **Statement:** Kite shall log through `os.Logger`, with the subsystem from the bundle identifier (falling back to
  the process name) and one category per kit plus one for the App.
- **Rationale:** `CLAUDE.md §6`.
- **Acceptance:**
  1. `LoggerFactory(subsystem:)` is built once in `AppEnvironment`.
  2. The categories are `LogCategory.processKit`, `.gitKit`, `.fileSystemKit`, `.terminalKit` and `.app`
     (name "App").
  3. Each kit's category is named after the kit.
- **Source:** `CLAUDE.md §4` (logger subsystem from the bundle), `§6`.
- **Verification hint:** `LoggerFactoryTests.swift::keepsSubsystem`, `::categoriesWithSameNameAreEqual`;
  `ProcessKitLogCategoryTests.swift::categoryIsNamedAfterKit` (and the same test in `GitKitLogCategoryTests.swift`,
  `FileSystemKitLogCategoryTests.swift`, `TerminalKitLogCategoryTests.swift`).

### NFR-MAINT-09 · Value-type models
- **Statement:** Kite's models shall be value types (`struct`, `enum`) that are `Sendable` and `Equatable`.
- **Rationale:** `CLAUDE.md §3`.
- **Acceptance:** The CoreKit models (`FileNode`, `GitStatus`, `ShellEnvironment`, `TerminalConfiguration`, …) and
  the App models in `App/Models/` conform.
- **Source:** `CLAUDE.md §3`.
- **Verification hint:** code review; `TerminalConfigurationTests.swift::equatableComparesEveryField`.

### NFR-MAINT-10 · Identifiers from the bundle
- **Statement:** Kite shall take its bundle identifier, logger subsystem and app name from `Bundle.main` and the
  configuration, never from literals.
- **Rationale:** `CLAUDE.md §4`.
- **Acceptance:** (1) The bundle id `com.kite.app` is set in `project.yml` only. (2) The subsystem and the app name
  are read in `AppEnvironment`.
- **Source:** `CLAUDE.md §4`; DECISIONS 2026-10-28 "Project structure".
- **Verification hint:** `BundleConfigurationTests.swift::hostAppHasBundleIdentifier`; code review of `App/Composition/AppEnvironment.swift`.

### NFR-MAINT-11 · Commits and decisions
- **Statement:** Kite's history shall use one Conventional Commit per completed step, and important decisions shall
  be recorded one per file in `docs/decisions/YYYY-MM/YYYY-MM-DD-<slug>.md` (date, author, decision, reason).
- **Rationale:** `CLAUDE.md §9.6`, `§9.7`.
- **Acceptance:** `scripts/git-hooks/commit-msg` rejects messages that are not Conventional Commits (installed by
  `make hooks`, which `make generate` runs). `docs/DECISIONS.md` has an entry per decision.
- **Source:** `CLAUDE.md §9.6–9.7`; DECISIONS 2026-10-29 "Commit message hook".
- **Verification hint:** review (DECISIONS 2026-10-29 "Commit message hook"); `git log`.

### NFR-MAINT-12 · No hardcoded paths
- **Statement:** Kite shall resolve every path at runtime (`FileManager` / `URL` APIs, the resolved PATH, the user
  database). It never hardcodes `/Users/…`, `/usr/local/bin` or `/opt/homebrew/…`, and has no hardcoded fallback
  shell.
- **Rationale:** `CLAUDE.md §4` ("Paths").
- **Acceptance:** The forbidden-pattern grep has no path hits in `App/` or `Packages/*/Sources`. `git` is found
  through `ExecutableLocating`, and the shell through `LoginShellResolver`.
- **Source:** `CLAUDE.md §4`; PROMPT "Acceptance criteria".
- **Verification hint:** grep (2026-10-29: no path hits); `PathExecutableLocatorTests.swift`, `LoginShellResolverTests.swift`.

---

## TEST — Testing

### NFR-TEST-01 · Swift Testing
- **Statement:** Kite's tests shall use Swift Testing (`import Testing`).
- **Rationale:** `CLAUDE.md §8`.
- **Acceptance:** No test file imports `XCTest` (grep: none found); tests use `@Test` and `#expect`.
- **Source:** `CLAUDE.md §8`.
- **Verification hint:** grep `import XCTest` over `AppTests` and `Packages` (no hits, 2026-10-29).

### NFR-TEST-02 · GitKit parser fixture coverage
- **Statement:** Kite's GitKit tests shall cover, with fixture output, every case listed in the PROMPT acceptance
  criteria.
- **Rationale:** PROMPT "Acceptance criteria"; `CLAUDE.md §5` ("Parsers are pure functions/types, fully unit-tested
  with fixture output").
- **Acceptance:** Each case below has at least one test:

| PROMPT case | Parser test (fixture) | Service test (temp repo) |
|---|---|---|
| clean repo | `GitStatusParserBranchTests.swift::cleanRepoHasBranchAndNoChanges` | `CLIGitServiceStatusTests.swift::cleanRepositoryWithCommit` |
| untracked | `GitStatusParserChangeTests.swift::untrackedFile` | `CLIGitServiceStatusTests.swift::untrackedFile` |
| staged + unstaged same file | `GitStatusParserChangeTests.swift::stagedAndUnstagedSameFile` | `CLIGitServiceStatusTests.swift::stagedAndUnstagedSameFile` |
| renamed | `GitStatusParserChangeTests.swift::renameHasOriginalPath`, `::renameWithSpacesInBothPaths` | `CLIGitServiceStatusTests.swift::stagedRenameHasOriginalPath` |
| deleted | `GitStatusParserChangeTests.swift::deletedStagedAndUnstaged` | `CLIGitServiceStatusTests.swift::deletedUnstagedAndStaged` |
| conflicted | `GitStatusParserChangeTests.swift::conflictsAreOnlyInConflicted` | `CLIGitServiceStateTests.swift::mergeConflictIsMergingAndConflicted` |
| names with spaces / unicode | `GitStatusParserPathTests.swift::pathWithSpaces`, `::vietnameseDiacritics`, `::emoji`, `::newlineInName` | `CLIGitServicePathTests.swift::unusualFileNames` |
| detached HEAD | `GitStatusParserBranchTests.swift::detachedHead` | `CLIGitServiceStatusTests.swift::detachedHeadReportsCommitOid` |
| no commits yet | `GitStatusParserBranchTests.swift::noCommitsYetIsUnborn` | `CLIGitServiceStatusTests.swift::noCommitsYetIsUnborn` |
| non-repo folder | not a parser case (the parser never sees it) | `CLIGitServiceStateTests.swift::folderOutsideAnyRepositoryIsNotARepository` |

- **Source:** PROMPT "Acceptance criteria"; `CLAUDE.md §5`.
- **Verification hint:** the tests in the table. There are also 18 malformed-input tests in
  `GitStatusParserMalformedTests.swift`.

### NFR-TEST-03 · Fakes and temporary repositories
- **Statement:** Kite's service tests shall use protocol fakes, and its git tests shall use temporary repositories
  that are isolated from the global git configuration.
- **Rationale:** `CLAUDE.md §8`.
- **Acceptance:** (1) Fakes exist: `FakeProcessRunner`, `FakeGit` (GitKitTests), and the fakes in `AppTests/Fakes/`.
  (2) `GitTestSandbox` sets `HOME` inside the sandbox, `GIT_CONFIG_NOSYSTEM=1`, and its own `GIT_CONFIG_GLOBAL`.
- **Source:** `CLAUDE.md §8`.
- **Verification hint:** code review (`Packages/GitKit/Tests/GitKitTests/GitTestSandbox.swift`, `FakeProcessRunner.swift`, `AppTests/Fakes/`).

### NFR-TEST-04 · No dependence on machine state
- **Statement:** Kite's tests shall not depend on the developer's machine state (paths, global git config, locale,
  user defaults).
- **Rationale:** `CLAUDE.md §8`.
- **Acceptance:**
  1. The lister tests pin the `en_US` locale.
  2. The hosted app uses in-memory settings and no restore under tests (FR-SET-10).
  3. The git sandbox is isolated (NFR-TEST-03).
  4. `TerminalEnvironmentMatchTests.swift::inAppTerminalMatchesLoginShell` uses a temp HOME with its own rc files,
     a shell (`zsh`, else `sh`) located on the system default search path and a marker tool; it reads none of the
     developer's rc files, tools or global config.

  Known exceptions:
  - The hosted test app resolves the user's login shell once at startup (`docs/slp/reports/07b-tree-git.md`).
- **Source:** `CLAUDE.md §8`; DECISIONS 2026-10-29 "Step 5" (locale argument).
- **Verification hint:** `FileManagerDirectoryListerTests.swift::collationFollowsTheInjectedLocale`;
  `AppEnvironmentIsolationTests.swift::isolatedStoreDoesNotSeeRealDefaults`;
  `TerminalEnvironmentMatchTests.swift::inAppTerminalMatchesLoginShell`; code review for the exceptions.

### NFR-TEST-05 · Every parser and service has tests
- **Statement:** Kite shall have tests for every parser and service.
- **Rationale:** `CLAUDE.md §8`; `§11` ("New logic has tests").
- **Acceptance:** The parsers and services below have test files:
  - `GitStatusParser`, `EnvironmentOutputParser`, `PathCoalescer`, `RepositoryProbe` (through the service tests),
    `WaitStatus`;
  - `FoundationProcessRunner`, `LoginShellResolver`, `LoginShellEnvironmentProvider`, `PathExecutableLocator`,
    `CLIGitService`, `CLIIgnoreChecker`, `FileManagerDirectoryLister`, `FSEventsFileWatcher`, `KiteTerminalSession`;
  - the App services and view models.

  At the time of writing, a grep for `@Test` functions finds 377 tests.
- **Source:** `CLAUDE.md §8`.
- **Verification hint:** review: DECISIONS 2026-10-29 "Step 7c": 377 tests pass (App 137, CoreKit 34, ProcessKit 55,
  GitKit 79, FileSystemKit 35, TerminalKit 37). Not covered by a test: the 800 ms coalescing cap; the "app became
  active" refresh; banner precedence (see the FR hints).

### NFR-TEST-06 · Gates are self-tested
- **Statement:** Kite's build gates shall be proven by their own test.
- **Rationale:** The gates once silently passed failures (DECISIONS 2026-10-29 "Build gates under GNU Make 3.81").
- **Acceptance:** `make test-gates` shows that a failing command, a failing Swift test and an unapproved warning
  each fail `build` and `test`, and that an approved warning does not.
- **Source:** DECISIONS 2026-10-29 "Build gates under GNU Make 3.81"; `docs/slp/README.md` "Zero-warning gate".
- **Verification hint:** `scripts/test-make-gates.sh`; review `docs/slp/reviews/fix-make-gates.md`.
