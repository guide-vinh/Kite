# Timing-budget tests are skipped on the gate runner only (CI2; PO-approved exception)
- **Date:** 2026-11-21
- **Author:** CI2; PO-approved exception

- **The gate workflow sets `KITE_SKIP_TIMING_BUDGET_TESTS=1`** (and `TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS=1`
  for the app tests), so the tests that assert a wall-clock budget are skipped there. PO decision, 2026-11-21: the runner
  skips the timing tests. Reason: the runner is a slower MacBook Air. `RestoredScrollbackFeedTimingTests` took 66 ms against its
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
