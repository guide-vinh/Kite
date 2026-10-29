# 0008 — Build failure propagation under GNU Make 3.81
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- `make build` / `make test` write logs for the warning gate (ADR 0005) with `cmd 2>&1 | tee <log>` recipes.
- The gate commit (`44f6260`) relied on `.SHELLFLAGS := -o pipefail -c`. macOS ships GNU Make 3.81, which ignores
  `.SHELLFLAGS`, so every piped recipe returned tee's status (0).
- Reproduced by the Supervisor: a CoreKit run with 13 failing expectations still let `make test` exit 0
  (brief `fix-make-gates.md`).

## Decision
- **`scripts/run-logged.sh <log> -- <cmd> [args...]`** (bash): creates the log's directory, runs
  `"$@" 2>&1 | tee "$log"`, exits with `PIPESTATUS[0]` (the command's status). If the command succeeded but tee
  failed, it exits with tee's status, so a missing log never passes silently. Bad arguments → usage, exit 2.
  No `eval`.
- **`Makefile`:** `.SHELLFLAGS` removed, `SHELL := /bin/bash` kept; the three piped recipes (`build`, the
  per-package loop in `test`, the app test) go through `$(RUN_LOGGED)`; logs keep their names in `build/logs/`; the
  `test` loop stops on the first failure (`|| exit 1`).
- **`make test-gates`** (`scripts/test-make-gates.sh`, slow, on demand, not part of `make test`) drives the real
  wrapper and gate through a throwaway Makefile with the same `make` binary, in a `mktemp -d` dir.

## Alternatives considered
- **`.SHELLFLAGS := -o pipefail -c`** — rejected: ignored by make 3.81 (the original bug).
- **Inline `set -o pipefail;` in each recipe** — rejected (brief design choice): one wrapper is reusable by the
  self-test and independent of make's shell flags.
- **`set -o pipefail` inside the wrapper** — rejected in favour of `PIPESTATUS`: with pipefail, when both the
  command and tee fail, the last non-zero status (tee's) wins; `PIPESTATUS` guarantees the command's status wins
  (report `fix-make-gates.md`).

## Consequences
### Positive
- A failing `xcodebuild`, `swift test` or warning gate now fails the target under make 3.81.
- `make test-gates` gives a repeatable proof, including a negative control.
### Negative
- Only GNU Make 3.81 was tested (only version installed); accepted by the Supervisor as a known limitation. The
  wrapper does not depend on make's shell flags.
- `make test-gates` builds a temp Swift package, so it is slow and not part of `make test`.
### Follow-ups
- The warning gate itself was made fail-closed in fix round 1 (`324fa92`); see ADR 0005.

## Evidence
- Lead demo: an injected `#expect(1 == 2)` in CoreKit → `make test` exit 2; removed → exit 0
  (review `fix-make-gates.md`). DECISIONS records the Supervisor's probe: a failing test gives exit 2.
- Peer's negative control with the old `"$@" 2>&1 | tee "$log"` wrapper: `failing-command`, `failing-swift-test`
  and `run-logged-status` FAIL (make exited 0).
- Re-run for this ADR on 2026-10-29: `make --version` → `GNU Make 3.81`; `make test-gates` → `PASS` for
  failing-command, failing-swift-test, unapproved-warning, approved-warnings-only, clean-pass, run-logged-status,
  gate-missing-log, gate-missing-allowlist, gate-unreadable-log; `INFO old-pipe-bug: reproduced under GNU Make
  3.81`; exit 0.
- Commits: `2b143e7` (fix), `7ccceac` (merge), `324fa92` / `c5f3ccc` (fail-closed gate).

## References
- [`../DECISIONS.md#2026-10-29--build-gates-under-gnu-make-381`](../DECISIONS.md#2026-10-29--build-gates-under-gnu-make-381)
  — "Build gates under GNU Make 3.81"
- [docs/slp/README.md](../slp/README.md) "Zero-warning gate"
- [Brief](../slp/briefs/fix-make-gates.md), [report](../slp/reports/fix-make-gates.md),
  [review](../slp/reviews/fix-make-gates.md) `fix-make-gates`
- [scripts/run-logged.sh](../../scripts/run-logged.sh), [scripts/test-make-gates.sh](../../scripts/test-make-gates.sh),
  [Makefile](../../Makefile)
- ADR [0005](0005-zero-warning-gate.md); commits `2b143e7`, `7ccceac`
