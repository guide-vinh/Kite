# LC6: the FSEvents stream is created off the main thread, WatchRoot stays, live-check copies leave Documents
- **Date:** 2026-11-26
- **Author:** LC6 Peer, Supervisor's brief; PO full authority 2026-11-24

- **Context:** In the attended LC5 run, 55 of 57 checks failed because the harness copy stopped answering right after
  it opened a project. All 55 hang samples show the same main-thread stack: `WorkspaceViewModel.run()` →
  `startWatching()` → `FSEventsFileWatcher.events` → `FSEventStreamCreate` (flag `kFSEventStreamCreateFlagWatchRoot`)
  → `watch_all_parents` → `open()`. The copy (a new ad-hoc identity) and its fixtures lived under
  `~/Documents/.../build/live-check/agent/`.
  - **Cause, proved.** The PO saw that every copy asks for permission to read Documents. The unified log agrees:
    `sandboxd` logs `request approval` and `tcc_send_request_authorization()` 72 ms after each project open. There were
    64 such requests between 21:05 and 21:49, about one per check, and some name
    `kTCCServiceSystemPolicyDocumentsFolder`. The kernel `open()` waits for that consent, and Kite waited with it on
    the main thread.
  - Real users hit the same thing the first time a project under Documents, Desktop or Downloads opens: the window
    beachballs until the prompt is answered, and a hung main thread can hide or delay the prompt.
- **Decision:**
  1. `FileWatcher.events(for:debounce:)` is `async` and never blocks the caller. `FSEventsFileWatcher` checks the
     root, creates the stream and starts it on the watch's own serial queue, which is also the session actor's
     executor. The caller is suspended through a checked continuation, and events are delivered as before.
     `FSEventStreamCreate` sits behind the internal `EventStreamStarting` protocol (`FSEventStreamFactory` in
     production), so tests can inject a starter that blocks.
  2. `WorkspaceViewModel.run()` awaits the start before it lists the root, as before, so no change is missed between
     the first listing and the live stream. The banner's Retry (`retryWatching()`) is `async` too.
  3. **NFR-PERF-09:** opening a project never holds the main thread longer than `Timing.projectOpenMainThreadBudget`
     (100 ms, under macOS's 250 ms hang threshold). `AppTests/WorkspaceBlockedWatchTests` holds the watcher's start
     for 2 s and measures a main-actor heartbeat. The longest stall was 1.99 s on the old code (3 runs: 1.993, 1.992,
     1.991 s) and 1–3 ms with the fix (2.3, 1.2, 2.8 ms). `FSEventsWatcherBlockedStartTests` shows the same without a
     clock: main-actor code runs while the real watcher's `FSEventStreamCreate` is blocked, and events arrive after.
  4. **`kFSEventStreamCreateFlagWatchRoot` stays.** It is the only signal that the project folder, or one of its
     parents, was moved, renamed or deleted (`RootChanged` → `requiresRescan`, so the tree lists again and shows the
     folder is gone). Without it the stream keeps watching a stale path and goes quiet. Its cost is the `open()` of
     the root and every parent, and that now happens off the main thread.
  5. **Harness:** the agent folder (copy, fixtures, stubs, PID file, explore lock and dumps) moves out of the checkout
     to `<system temp folder>/com.kite.app.agentcheck/agent/`, resolved at run time
     (`AgentPaths.defaultAgentBase`). `~/Library/Caches/<copy id>/` was rejected because `cleanup` deletes the copy's
     Caches folder. `ProtectedFolderGuard` refuses to put the agent folder, the copy, the fixtures or any URL opened in
     the copy under Documents, Desktop or Downloads. Those folders come from `FileManager.urls(for:in:)`, with `..`
     and symbolic links resolved. Evidence and the heavy lock stay in the checkout, because only the harness writes
     them. Verified with 10 background probes in the new folder (LC5's dbd7e452 build, no activation): all 10
     answered Accessibility after the open and quit in about 117 ms. `sandboxd` logged 0 `request approval` lines,
     and no `DocumentsFolder` line mentioned the copy.
- **Alternatives considered:**
  - Drop `WatchRoot`: the main-thread hang would have gone, but root moves would no longer be detected, and the
    stream's creation can still block on other kernel waits. Rejected; moving the work off the main thread fixes
    both.
  - Keep the protocol synchronous and create the stream in the background: a creation failure could then no longer
    raise the watch-failure banner synchronously (FR-TREE-10). Rejected.
  - List the root while the watch starts: this risks missing changes made between the listing and the live stream,
    and in the consent case the listing waits for the same prompt anyway. Rejected.
  - Keep the copy in the checkout and pre-grant access: this would need TCC changes, which are forbidden. Rejected.
- **Consequences:** A project under a protected folder still waits for the user's consent on first open, but the
  window stays responsive and the prompt can show. The tree appears once the watch has started. Every `FileWatcher`
  fake is `async`. The LC5 copy and its LaunchServices registration are still at
  `<main>/build/live-check/agent/`: the new harness does not clean that folder, and removing it needs the PO. The
  PO-attended classic run with the new harness is still to come.
