# Step 5 FileSystemKit accepted
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **Approved exception: the 50k-entry listing perf test is opt-in** (`KITE_PERF_TESTS=1`).
  - Creating 50k files backs up fseventsd: with the perf test enabled, 2 watcher tests time out at 5 s (Supervisor
    reproduced 2 failures).
  - Run on its own, it passes (`--filter listsFiftyThousandEntries`). Supervisor's run: min 0.584 s, median
    0.588 s, max 0.598 s (Debug), under the 1 s budget.
  - Step 8 adds an isolated `make perf`.
- **Observed risk for step 8 to measure:** bulk file creation (e.g. `npm install`) can delay FSEvents delivery by
  seconds. Measure latency against the ~1 s target in the running app.
- **The 800 ms coalescing cap has no deterministic test** (it would need an injected clock). Accepted for Phase 1.
- **Known limitations, passed to step 7b:**
  - when `.git` is a file (worktree or submodule checkout), no git-metadata events are produced;
  - directory URLs in events end with `/`, so compare standardized file-path URLs;
  - not run on macOS 14.
- **The lister takes a `locale` argument;** tests pin `en_US` (§8, no dependence on machine state).
- ADR: [0011](../0011-filesystemkit-listing-and-watcher.md)
