# 0018 — Terminal session lifecycle and ⌘W / ⌘T focus routing
- **Status:** Accepted (amended 2026-10-30 by [0023](0023-multi-window-per-project.md), and on 2026-10-30 to confirm
  before ending running processes; see the "Amendment" sections below)
- **Date:** 2026-10-29

## Amendment 2026-10-30 — one window per project (ADR 0023)
This amendment overrides the parts of the decision below that assume a single window:
- **Sessions end when their window closes.** Each project window owns its workspace. When the hosting `NSWindow`
  posts `willCloseNotification`, `WorkspaceRegistry.close(_:)` calls `WorkspaceViewModel.close()`, which saves the
  layout and calls `terminateAll()` for that window's terminal tabs only; other windows' sessions keep running.
  "Sessions survive window close and reattach" no longer holds; neither does "until another project opens" (opening
  another project now opens another window and closes nothing).
- **App quit:** `NSApplication.willTerminateNotification` calls `WorkspaceRegistry.prepareForTermination()`, which
  closes every workspace (no longer `WorkspaceView`'s own observer).
- **⌘W** acts on the key window: close its terminal tab when a terminal view has focus and tabs exist, otherwise
  close that window (which ends its sessions as above). Routing itself is unchanged.
- **⌘T stays free** because project windows set `tabbingMode = .disallowed` (`ProjectWindowObserverView`) and the
  Welcome window is a single `Window` scene; the statement "the main window is a single `Window` scene" below is
  superseded.
- The negative consequence "Sessions of a closed window keep running until another project opens or the app quits"
  no longer applies; the positive "A closed window does not lose running terminal work" no longer applies either.

## Amendment 2026-10-30 — confirm before ending running processes
Like Terminal.app, Kite asks "Do you want to terminate running processes …?" (Terminate / Cancel) before it ends a
session whose foreground process is something other than its idle login shell. Idle shells close without asking.
- **Detection (TerminalKit):** `SwiftTermSession.foregroundActivity()` reads the shell pid and the pty master
  (`LocalProcess.childfd`) on the main actor and duplicates the descriptor there (`F_DUPFD_CLOEXEC`), so a later
  `terminate()` cannot make the probe read a reused descriptor number. `LibprocForegroundProcessInspector` (behind
  CoreKit's `ForegroundProcessInspecting`, injected through `SwiftTermSessionProvider` by `AppEnvironment`) runs
  `@concurrent`, off the main actor, and always closes the duplicate: `tcgetpgrp` equal to the shell pid (or `-1`)
  is `.idle`; another group is `.running` with its processes named by libproc (`proc_listpids(PROC_PGRP_ONLY)`,
  `proc_pidpath` last component, else `proc_name`; the group leader when the list cannot be read). No shell-outs.
  Not started, exited or terminating sessions are `.idle`. Process names are never logged.
- **Where it asks (App):** × on a tab and ⌘W (`requestCloseTab(id:)` / `requestCloseSelectedTab()`), closing a
  project window (`WorkspaceViewModel.shouldCloseWindow`), quitting (`TerminationGuard`). Tabs without a running
  shell close without probing. `closeTab(id:)` stays the unconditional primitive. The question is a
  `TerminalTerminationPrompter` per window (same contract as `UnsavedChangesPrompter`), shown by
  `TerminalTerminationDialog` on a different view than the unsaved-changes dialog.
- **Sequence, not combined:** window close and quit ask the terminal question first, then the existing
  unsaved-changes questions; Cancel at the terminal question stops everything. Quit shows ONE terminal question
  listing the busy tabs of all windows (`<project> — <tab>: names`), in the first open window that has a busy tab.
  Reason: the terminal question is Terminate / Cancel for many tabs at once, the save question is Save / Don't Save /
  Cancel per document; merging them would change the accepted editor flow.
- **Known limitation:** `exec program` replaces the shell in place (same pid and process group), so it reads as idle
  and closes without asking.

## Context
- A terminal session owns a child shell. It must never be left as a zombie, and ending it must not block the main
  thread (CLAUDE.md §3).
- Step 6 (TerminalKit) made `deinit` clean up a session released while its shell runs; the Lead asked that 7c still
  call `terminate()` on tab close so the exit is reported (review `06-terminalkit.md`, open item 2).
- ⌘W is also the system File > Close (window) shortcut. 7a handed the clash to 7c (STATE; DECISIONS "Step 7a").
- CLAUDE.md §4: keyboard shortcuts are defined in one `ShortcutRegistry`.

## Decision
- **Ending a session (TerminalKit):**
  - `SwiftTermSession.terminate()` is non-blocking: SwiftTerm closes the PTY and sends SIGTERM, then
    `ChildProcessReaper` reaps off the main thread and sends SIGKILL after `TerminalKitTiming.terminationGracePeriod`
    (2 s) (`SwiftTermSession.swift:114-128`, `TerminalKitTiming.swift:4`).
  - A session released without `terminate()` is killed and reaped in `deinit`: SIGHUP and SIGTERM, then
    `reaper.reapDetached(pid:)` (SIGKILL after the grace period, then `waitpid`) on a background queue; `onExit` is
    not called (`SwiftTermSession.swift:13-15, 137-147`; `ChildProcessReaper.swift:5, 24, 42`).
- **The app calls `terminate()` explicitly:**
  - on tab close: `TerminalTabsViewModel.closeTab(id:)` (`TerminalTabsViewModel.swift:108-113`);
  - on restart of a tab, before the new session starts (`restart(id:)`, line 131);
  - when the workspace goes away: `terminateAll()` (lines 153-157), called by `WorkspaceViewModel.close()`
    (`WorkspaceViewModel.swift:127-129`), which runs when another project opens
    (`ProjectPickerViewModel.swift:143`) and on `NSApplication.willTerminateNotification` (`WorkspaceView.swift:26-27`).
- **Sessions survive window close and reattach:** `WorkspaceView.onDisappear` only saves the layout
  (`WorkspaceView.swift:20-21`), so sessions stay alive in the workspace view model until another project opens or
  the app quits, and are re-hosted when the window reopens (review `07c-terminal-ui.md`, design choice; DECISIONS
  "Step 7c").
- **One ⌘W menu item, routed by focus:**
  - `TerminalCommands` replaces the system Close item (`CommandGroup(replacing: .saveItem)`) with one item
    (`TerminalCommands.swift:28-35`).
  - `CloseCommandRouter.route(terminalFocused:hasTabs:hasWindow:)` returns `.closeTab` only when a terminal view has
    keyboard focus and a tab exists, `.closeWindow` otherwise, `.none` (item disabled) with no key or main window
    (`CloseCommandRouter.swift:15-19`).
  - `.closeWindow` sends `performClose(_:)` through the responder chain; the route is re-evaluated at click time
    (`TerminalCommands.swift:56-65`).
  - Focus comes from the host view observing `NSWindow.firstResponder` (`TerminalHostContainerView.swift:31`) and
    reporting it with `updateFocus(tabID:isFocused:)`.
- **⌘T** opens a terminal tab (`CommandGroup(after: .newItem)`, `TerminalCommands.swift:19-26`). It is free because
  the main window is a single `Window` scene without automatic tabbing (`ShortcutRegistry.swift:8`).
- **Shortcuts only from `ShortcutRegistry`:** ⌘O `openFolder`, ⌘T `newTerminalTab`, ⌘W `closeTerminalTab`
  (`ShortcutRegistry.swift:3-15`).

## Alternatives considered
- **Two ⌘W menu items (system Close plus Close Tab)** — rejected because two items with the same key equivalent would
  compete (`TerminalCommands.swift:7-8`).
- **Rely on `deinit` alone to end sessions** — rejected; `deinit` only guarantees reaping, `onExit`/`exitStatus` are
  not reported (review `06-terminalkit.md`, open item 2).
- **End sessions when the window closes** (not recorded in sources as an option) — the accepted choice keeps them
  alive (DECISIONS "Step 7c").

## Consequences
### Positive
- No zombie shells, also when a session is dropped without `terminate()` (step-6 drop tests; mutation check by the
  Peer, review `06-terminalkit.md`).
- The main thread never waits for a shell to exit.
- A closed window does not lose running terminal work.
### Negative
- **SIGKILL targets the shell PID only, not its process group.** A background grandchild that ignores SIGHUP can
  outlive the session (report `06-terminalkit.md`; accepted for Phase 1, DECISIONS "Step 6").
- Sessions of a closed window keep running until another project opens or the app quits.
- Whether the ⌘W label and disabled state refresh live is not verified; the action re-checks at click time, so it
  never closes the wrong thing (DECISIONS "Step 7c"; report `07c-terminal-ui.md` "Not verified").
### Follow-ups
- The user checks ⌘W focus routing live (DECISIONS "Step 7c").
- Step 8: review link clicks in the terminal (DECISIONS "Step 7c").

## Evidence
- Step-6 review: `terminate()` idempotent and non-blocking; reaper uses `waitid(WNOWAIT)`, guards SIGKILL against PID
  reuse, then `waitpid`; `onExit` fires once (tested, including `processIsGone`).
- 7c review: "terminate on close and on workspace teardown"; restart ignores the old session's late `onExit`.
- 7c verification on main: 377 tests pass, lint clean (DECISIONS "Step 7c").
- Contradiction (older vs newer): the 7c report's round-0 note says that with no window "⌘W 'Close' stays enabled";
  the current code disables it (`.none`, `TerminalCommands.swift:35`) and DECISIONS "Step 7c" (newer) says only that
  the disabled state "may not refresh live with no window".

## References
- [DECISIONS — Step 6 TerminalKit accepted](../DECISIONS.md#2026-10-29--step-6-terminalkit-accepted)
- [DECISIONS — Step 7c terminal UI accepted](../DECISIONS.md#2026-10-29--step-7c-terminal-ui-accepted-phase-1-mvp-features-complete)
- [DECISIONS — Step 7a App shell accepted (⌘W clash)](../DECISIONS.md#2026-10-29--step-7a-app-shell-accepted-recorded-retroactively)
- Review/report [`06-terminalkit.md`](../slp/reviews/06-terminalkit.md) / [report](../slp/reports/06-terminalkit.md);
  brief [`07c-terminal-ui.md`](../slp/briefs/07c-terminal-ui.md), review
  [`07c-terminal-ui.md`](../slp/reviews/07c-terminal-ui.md), report [`07c-terminal-ui.md`](../slp/reports/07c-terminal-ui.md)
- Commits: merge `0e5da44` (step 6), merge `add2942` (step 7c)
- Related: [0012](0012-terminal-session-view-anyobject.md), [0013](0013-terminal-escape-sequence-security.md)
