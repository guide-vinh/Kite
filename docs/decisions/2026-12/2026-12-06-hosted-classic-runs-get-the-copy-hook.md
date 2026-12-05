# Hosted classic live-check runs launch the copy with its hook
- **Date:** 2026-12-06
- **Author:** ATTENTION Peer (PLAN-021 track 3), recorded by the Peer

- **Context:** MATRIX A2/A3 C6 (row click and ⌃⌥⌘N after an update relaunch) need real pointer and keys (hosted,
  classic mode) and the update relaunch, which only the copy's `updateRelaunch` hook command can start (Sparkle's
  relaunch path). The harness launched the hook in background mode only, so `updaterelaunch` failed in classic mode.
- **Decision:** `CopyHookPolicy.usesHook(mode:environment:)` (LiveCheckCore): background mode, or classic mode on a
  GitHub-hosted runner (`RUNNER_ENVIRONMENT=github-hosted`, `GITHUB_ACTIONS=true`). `LiveRun` and `CheckContext`
  launch with it; `InputGate.sendUpdateRelaunch` accepts it; `UpdateRelaunchDriver.waitForQuit` answers the quit
  question by AXPress in classic mode. Keys and clicks keep their classic routes; the hook only listens.
  Tests: `CopyHookPolicyTests`.
- **Alternatives considered:** a background-mode step file on the hosted runner (its row clicks would then be hook
  clicks, not the real pointer); leaving C6 not run (the brief forbids shipping pointer rows "not run").
- **Consequences:** Every hosted classic run now has the hook installed in the copy (a listener only). On the PO's
  Mac classic mode is unchanged (no hook).
