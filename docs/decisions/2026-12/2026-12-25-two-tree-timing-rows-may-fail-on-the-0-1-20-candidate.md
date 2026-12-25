# Two tree timing rows may fail on the 0.1.20 candidate
- **Date:** 2026-12-25
- **Author:** Supervisor, approved by the PO on 2026-12-25

- **Context:** HARNESS0120 made the treefiles rows of the live check read the tree correctly. `a1-plain` still fails now
  and then (1589 ms against 1500 in one of three repeats, run 51507350862) and so does `a5-busy` (1243 ms against 1000,
  run 51507300093). Measured on a Release build without an Accessibility client (runs 51715324996 and 51715364279), one
  new file in a Files tree of about 500 rows keeps the app's main thread busy for 0.3 to 0.43 s, and 500 new files for
  0.6 to 0.74 s. The time is in SwiftUI's `OutlineListCoordinator.diffRows`. The harness's own reads add nothing
  measurable. The cause of `a5-busy`'s late row is not known.
- **Decision:** the two rows are named exceptions for the 0.1.20 candidate, only when a time is over its limit. The limits
  and the checks stay, and a failed row is still reported as FAIL. Any other failure in these rows blocks the candidate.
- **Alternatives considered:** raising the limits (hides a real stall); dropping the rows (loses the check); fixing the
  app first (its own task, the candidate would wait for it).
- **Consequences:** the update cost of a long Files tree needs its own app task. The exceptions end with that fix.
