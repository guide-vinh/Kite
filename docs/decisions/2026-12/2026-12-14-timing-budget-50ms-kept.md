# The 50 ms restore-feed timing budget stays as it is, as a report step
- **Date:** 2026-12-14
- **Author:** Supervisor (PO full authority 2026-11-24, batch brief next0118); recorded by Lead NEXT0118

- **Context:** `RestoredScrollbackFeedTimingTests.kiteFeedsTheLargestRestoreWithinTheBudget`
  (Packages/TerminalKit/Tests/TerminalKitTests/Restore/) measures the feed of the largest restored scrollback against a
  50 ms stall budget. GitHub-hosted runners measure 39 to 69 ms, so it sometimes fails there. Brief
  docs/slp/handoff/work/next0118/BRIEF.md, "Decisions taken now".
- **Decision:** The budget number stays 50 ms. The test keeps its `.timingBudget` tag and stays in the gate's REPORT step
  (report-only, as for every timing-budget test since 2026-11-21); a red line there does not block a merge or a release.
- **Alternatives considered:** Raising the budget to fit hosted runners: rejected, the number describes the user's Apple
  Silicon machine, not a shared runner, and raising it would hide a real regression locally. Removing the test: rejected,
  it is the only guard on the restore stall.
- **Consequences:** Hosted gate summaries may list this test under REPORT failures; readers treat it as known and do
  not retry or relax it. A local gate run above 50 ms is a real regression to investigate.
