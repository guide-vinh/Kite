# The gate is build + test; the rest is report-only (CI2; PO decision)
- **Date:** 2026-11-21
- **Author:** CI2; PO decision

- **PO decision, 2026-11-21: the gate is build and test only.** `scripts/gate.sh` is the one gate, both on this Mac and on the runner
  (`.github/workflows/gate.yml` calls it). Its exit status is the result of `make generate build test` alone, run
  with these settings:
  - the timing-budget tests are skipped (`KITE_SKIP_TIMING_BUDGET_TESTS`);
  - `CHECK_WARNINGS=true` turns off the per-log warning checks;
  - `PIN_PREREQ=resolve-pins` turns off the pin checks, while the resolve still runs.

  The compiler settings stay the project's own, so compiler warnings are still errors.
- **Report-only:** these always run after the blocking step and never change the exit status:
  - the timing-budget tests at full budgets. A failing test is rerun alone once, and both results are reported. This
    replaces the line "the local gate still runs them at full budgets before every merge" in the entry above: a timing
    failure is now reported, not blocking, on both machines.
  - `make lint`;
  - `make verify-pins`;
  - `scripts/check-warnings.sh`.

  A summary block at the end of the log (and in `build/gate-summary.txt`) gives one line per step: BLOCKING or REPORT,
  name, exit status, short reason.
- **Reported problems are still fixed:** an unapproved warning, a lint finding or a pin mismatch in the summary is
  fixed as before. It just no longer fails the gate on its own.
- **Makefile:** a new `resolve-pins` target holds the resolve. `verify-pins` depends on it, and `build` and `test`
  depend on `$(PIN_PREREQ)` (default `verify-pins`). Reason: the gate needs the resolve without the checks. Plain
  `make build` and `make test` behave as before.
