# Build gates under GNU Make 3.81
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **The `.SHELLFLAGS` pipefail approach never worked** (macOS make 3.81 ignores it), so piped build and test recipes
  masked failures.
- **Fix: `scripts/run-logged.sh`** propagates the command's status. `make test-gates` proves it, and so did a
  Supervisor probe: a failing test gives exit 2.
- **The warning gate must fail closed when the log or allowlist is missing** (fix round requested).
- **Known limitation:** only make 3.81 was tested.
- **Step 4:** `CLIIgnoreChecker` uses `git check-ignore -z -- <paths>` in batches (option B). `ProcessRunner` stdin
  support is deferred until a feature needs it. `GitKitTests` may depend on `ProcessKit` (test target only).
- **Correction (2026-10-29): option B is infeasible.** git 2.56.0 rejects `check-ignore -z` without `--stdin`
  (`fatal: -z only makes sense with --stdin`, exit 128; reproduced by the Supervisor), and output without `-z` is
  C-quoted, which §5 forbids.
  - **Decision: option A.** `ProcessRunner` gains `standardInput: Data?`. An extension keeps the 5-argument
    signature, so existing callers are unchanged.
  - **The change to accepted step-2 code** is limited to the runner, the protocol, one helper and the fake, and is
    re-reviewed in step 4.
  - **Lesson:** the Supervisor decided B without checking git's real behaviour. Verify tool behaviour before choosing.
- ADR: [0008](../0008-build-failure-propagation-make-381.md), [0009](../0009-process-runner-stdin.md), [0005](../0005-zero-warning-gate.md)
