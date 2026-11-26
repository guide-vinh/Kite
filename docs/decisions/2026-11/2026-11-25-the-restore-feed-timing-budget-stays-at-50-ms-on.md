# The restore-feed timing budget stays at 50 ms on a Debug build; the runner failure stays report-only (G10a; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** G10a; Supervisor, PO full authority 2026-11-24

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
