# An update relaunch waits for running terminal commands; an idle agent does not hold it
- **Date:** 2026-12-04
- **Author:** Supervisor (PO full authority 2026-11-24), brief UPDATEWAIT; recorded by the Peer

- **Context:** the PO installed a Kite update while a Claude Code session in a Kite tab ran a 15-minute
  `scripts/gate-local.sh`; the relaunch ended it ("Terminated: 15"). Sparkle quits the app with a quit Apple event, so
  the existing quit question (`TerminationGuard`) did ask, but it lists every Claude Code tab as busy (an agent idle at
  its prompt too), so the one tab whose script mattered could not be told apart, and nothing offered to wait. Claude Code
  runs each tool command in a new session (`setsid`, checked with `ps` on this Mac): the script is a child of the agent
  but not in the pty's foreground process group, while an idle agent's helpers (MCP servers, `caffeinate`) are.
- **Decision:** `UpdateFeedFallbackDelegate` implements Sparkle's
  `updater(_:shouldPostponeRelaunchForUpdate:untilInvokingBlock:)` and forwards it (`SparkleUpdateChecker` →
  `UpdateChecking.shouldPostponeRelaunch` → `UpdatesViewModel.shouldPostponeRelaunch`) to `UpdateRelaunchGuard`
  (composition root: `AppEnvironment+UpdateWait`). The guard always holds the relaunch, probes every open project's tabs
  (`TerminalTabsViewModel.updateBusyTabs`, rule `blocksUpdate`: the idle shell never holds it, any other foreground job
  does, Claude Code / Codex only while one of its foreground group's processes has a child in another process group,
  `AgentCommandReporting.runsDetachedCommand` read with libproc in TerminalKit) and, with none busy, resumes the relaunch
  at once (today's flow). Otherwise one dialog (`UpdateWaitDialog` / `UpdateWaitPrompter`, in the window of the first
  project with a busy tab, brought forward) says "N terminals are still running commands. Kite restarts to update and
  these commands will stop." with the busy tabs, and offers **Update When They Finish** (default, Return: the guard
  probes again every `Timing.updateWaitPollInterval` and resumes Sparkle's relaunch once none is busy), **Update Now**
  (resume now) and **Later** (Escape or a dismissal: the relaunch stays held; Sparkle installs the update when Kite
  quits, without relaunching). Strings in `Terminal.xcstrings` (EN, VI). The AUTORESUME marker is still written by
  `updaterWillRelaunchApplication`, which Sparkle calls only after the hold is released, so it names the agents running
  at the real relaunch. A Debug-only live-check hook command (`updateRelaunch`, `LiveCheckUpdateRelaunch`) runs the same
  sequence without installing anything.
- **Alternatives considered:** counting every foreground job as busy, as the quit question does — rejected: every
  Claude Code tab would hold every update, and those sessions are resumed after the relaunch anyway (AUTORESUME).
  Watching the agent's turn state (busy/idle from its title or hooks) — rejected: it says nothing about a background
  task the agent started, and the process tree is the fact that decides whether a command dies. Sparkle's
  `updaterShouldRelaunchApplication` returning `false` — rejected: it aborts the install instead of holding it.
- **Consequences:** the quit question that follows "Update Now" still asks about busy tabs (Terminate / Cancel), so a
  relaunch never ends a command without an explicit answer. Sparkle asks the delegate once per update driver; a later
  "Install and Relaunch" of the same held update goes straight to the quit question. Limits: Codex is assumed to start its
  commands outside its group (not verified with the real CLI); an agent that is thinking but runs no command does not
  hold the update (its session resumes after it, AUTORESUME); a short-lived hook or status-line command of an idle agent
  can show the dialog for that moment. Live checks `AR.relaunch` and `UW.wait` (background mode, fixture shell whose
  PATH has only the stubs) prove the sequence on the copy; evidence in `docs/slp/handoff/work/autoresume/`.
