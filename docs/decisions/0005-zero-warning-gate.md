# 0005 — Zero-warning gate with an exact allowlist, fail closed
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §9.2: warnings are treated as errors. Our Swift targets already compile with warnings as errors
  (ADR 0001), but build/test logs also contain `warning:` lines from tools.
- Two such lines do not come from our code and cannot be turned off by a build setting (recorded 2026-10-28):
  - Xcode's `appintentsmetadataprocessor`:
    `warning: Metadata extraction skipped, no AppIntents.framework dependency found`
  - SwiftPM, while packaging SwiftTerm's resource bundle:
    `warning: missing creator for mutated node: ('…/SwiftTerm_SwiftTerm.bundle/Contents/MacOS')`

## Decision
- **The two lines are approved exceptions** (Supervisor, under the authority delegated on 2026-10-29), each one an
  anchored extended regex in `scripts/allowed-warnings.txt`:
  - `appintentsmetadataprocessor\[[0-9]+:[0-9]+\] warning: Metadata extraction skipped, no AppIntents\.framework dependency found$`
  - `^warning: missing creator for mutated node: \('.*/SwiftTerm_SwiftTerm\.bundle/Contents/MacOS'\)$`
- **`make build` and `make test` fail on any other `warning:` line.** Each log in `build/logs/` (`build.log`,
  `test-<Kit>.log`, `test-app.log`) goes through `scripts/check-warnings.sh <log> <allowlist>`.
- **Adding a line to the allowlist is a Supervisor decision** and must be recorded in `DECISIONS.md` with the exact
  text and the reason (`docs/slp/README.md`, "Zero-warning gate").
- **Fail closed (fix round, commit `324fa92`):** a wrong/empty argument, a missing or unreadable log, or a missing
  or unreadable allowlist exits 2 with a message on stderr. Unexpected warnings exit 1.

## Alternatives considered
- **Silencing the two warnings with a build setting** — not possible (per DECISIONS: "cannot be turned off by a
  build setting").
- **Allow by substring or by tool** — not chosen; entries are anchored regexes. Not otherwise recorded.
- **Gate that passes when its input is missing** (behaviour before `324fa92`) — rejected by the Supervisor after
  the Peer found that `check-warnings.sh` exited 0 for a missing log.

## Consequences
### Positive
- A new warning anywhere (our code, Xcode, SwiftPM, tests) fails the step.
- The gate cannot pass because a log or the allowlist is missing.
### Negative
- The SwiftTerm entry allows any path prefix (`.*`) before `/SwiftTerm_SwiftTerm.bundle/Contents/MacOS`; the
  bundle name and suffix are exact.
- New Xcode versions may emit new tool warnings that need a recorded Supervisor decision.
### Follow-ups
- Under make 3.81 the gate's piped recipes masked failures until `2b143e7`; see ADR 0008.

## Evidence
- Negative tests (per DECISIONS): an injected compiler warning, and the same "missing creator" warning for a
  different bundle; both rejected with exit 1.
- `make test-gates` cases `unapproved-warning`, `approved-warnings-only`, `gate-missing-log`,
  `gate-missing-allowlist`, `gate-unreadable-log` all PASS (review `fix-make-gates.md`, fix round 1). Peer's
  negative control with the pre-fix script: the three gate cases FAIL.
- Re-run for this ADR on 2026-10-29: `scripts/check-warnings.sh /nonexistent.log scripts/allowed-warnings.txt` →
  `check-warnings: log file missing or unreadable: /nonexistent.log`, exit 2; `make test-gates` → 9 PASS, exit 0.
- Commits: `44f6260` (gate + allowlist), `324fa92` (fail closed), `c5f3ccc` (merge).

## References
- [`../DECISIONS.md#2026-10-28--known-non-diagnostic-build-output--resolved-2026-10-29`](../DECISIONS.md#2026-10-28--known-non-diagnostic-build-output--resolved-2026-10-29)
  — "Known non-diagnostic build output → resolved 2026-10-29"
- [`../DECISIONS.md#2026-10-29--build-gates-under-gnu-make-381`](../DECISIONS.md#2026-10-29--build-gates-under-gnu-make-381)
  — "Build gates under GNU Make 3.81" (fail-closed bullet)
- [scripts/allowed-warnings.txt](../../scripts/allowed-warnings.txt),
  [scripts/check-warnings.sh](../../scripts/check-warnings.sh), [Makefile](../../Makefile)
- [Brief](../slp/briefs/fix-make-gates.md), [report](../slp/reports/fix-make-gates.md),
  [review](../slp/reviews/fix-make-gates.md) `fix-make-gates`; [docs/slp/README.md](../slp/README.md)
- ADR [0008](0008-build-failure-propagation-make-381.md)
