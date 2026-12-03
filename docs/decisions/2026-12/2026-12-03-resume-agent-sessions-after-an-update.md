# AI sessions resume on their own after an update relaunch; Resume All for other relaunches
- **Date:** 2026-12-03
- **Author:** Lead (PO full authority 2026-11-24), brief AUTORESUME; recorded by the Peer

- **Context:** every Kite update relaunch ends all terminals, so each Claude Code / Codex session had to be started
  again by hand (PO, 2026-12-03). A restored tab only offered Resume per tab (G4,
  `TerminalTabsViewModel+Resume`).
- **Decision:** when Sparkle is about to relaunch into an installed update (`SPUUpdaterDelegate`
  `updaterWillRelaunchApplication`, in `UpdateFeedFallbackDelegate` → `SparkleUpdateChecker` →
  `UpdateChecking.willRelaunchForUpdate` → `UpdatesViewModel.willRelaunchForUpdate`), the composition root
  (`AppEnvironment+UpdateResume`) writes a one-shot marker (`AppSettings.updateRelaunchMarker`,
  `UpdateRelaunchMarker`): per open project, the index of each terminal tab whose `runningAgent` is set and the agent
  kind; plus the writing build and time. The next launch reads and removes it before any project restores
  (`UpdateRelaunchResumes.consume`) and keeps its tabs only when the build differs and the marker is at most
  `Timing.updateResumeMarkerMaxAge` old. After a project's restore (`+Restore`), its panel takes its tabs once
  (`+UpdateResume`) and, with Settings → General → AI agents → "Resume agent sessions after an update" on (default),
  types each matching tab's Resume offer line through the offer's own path (`typeResumeLine` → `typeAgentLine`: tool
  check, session baseline, idle-shell probe), in strip order, `Timing.updateResumeFirstDelay` then
  `Timing.updateResumeStagger` apart. A tab is typed into only when its shell runs, printed output, its shell
  integration (when on) saw the first prompt mark and it is not at a secret prompt, and the probe says the shell is in
  the foreground; otherwise it is checked again `Timing.updateResumeRetryInterval` later, at most
  `Limits.updateResumeReadinessChecks` times, and then keeps its offer. A tab must still offer the same agent kind; a
  tab that ran no agent is never typed into. Setting off: offers only. File → Resume All AI Sessions (⌃⌥⇧⌘T,
  `ShortcutRegistry.resumeAllAISessions`, both presets) types every Resume offer of the key window's terminal panel.
- **Alternatives considered:** passing the resume line as the restored shell's startup command (typed at the first
  prompt by `TerminalStartupCommandGate`) — rejected: it skips the tool check and the session baseline the Resume
  offer uses, and types even when the tab's shell runs something else. Marking the records themselves
  (`TerminalTabRecord`) — rejected: a format change for a one-shot fact, and it would outlive the relaunch. Keying the
  marker by session id — rejected: a tab can run an agent whose id is not known yet (the picker line).
- **Consequences:** only Sparkle's "install and relaunch" path resumes on its own; an update installed on quit (no
  relaunch) or a normal launch shows the offers, and Resume All takes them at once. Resume All acts on the key
  window's active project only (the focused terminal panel). Not exercised against a real Sparkle install in tests:
  the delegate method is a one-line forward; the marker, the consume and the resume flow are unit-tested with fakes.
