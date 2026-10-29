# 0011 — Lazy listing and debounced FSEvents watcher
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §7: the file tree loads lazily per folder and handles 50k files; FSEvents changes are debounced (constant
  in `Timing`) and only affected subtrees refresh.
- CLAUDE.md §8: no test may depend on machine state (for example the locale).
- CoreKit protocols `DirectoryListing` and `FileWatcher`; implemented in FileSystemKit (step 5), consumed by the App
  file tree (step 7b).

## Decision
- **Lister (`FileManagerDirectoryLister`):** exactly one level, never recurses, never follows symlinks; `@concurrent`;
  prefetched resource keys; dotfiles and hidden items only with `includeHidden`; packages and symlinks are not
  expandable; errors map to `FileSystemError`.
- **Sorting takes an injected `locale`** (default `.autoupdatingCurrent`) and uses
  `compare(_:options:[.caseInsensitive,.numeric,.widthInsensitive],locale:)`; tests pin `en_US`.
- **Watcher (`FSEventsFileWatcher`, `WatchSession`):** trailing debounce, capped at
  `FileSystemTiming.maxCoalescingDelay` (800 ms) from the first pending event, so continuous writes still refresh
  within about 1 s. `FileSystemTiming`: `defaultDebounce` 200 ms, `streamLatency` 50 ms. The App uses
  `Timing.fileEventDebounce` = 200 ms.
- **Coalescing (`PathCoalescer`, pure):** each path maps to its parent directory; paths outside the root are dropped;
  `.git/objects`, `.git/logs`, `.git/lfs` noise is dropped; `.git/HEAD`, `.git/index`, refs, `packed-refs`,
  `MERGE_HEAD`, `CHERRY_PICK_HEAD`, `REVERT_HEAD` and `rebase-*` set `gitMetadataChanged`; drop/root flags set
  `requiresRescan`. The root is resolved with `realpath(3)` and results are expressed under the caller's URL.
- **The 50k-entry listing perf test is opt-in** (`KITE_PERF_TESTS=1`, `--filter listsFiftyThousandEntries`).
- **App integration (7b):** compare standardized directory URLs (event URLs end with `/`); because a `.git` *file*
  yields no git-metadata events, also refresh git status on any change at the repo root (STATE "7b, FS events").

## Alternatives considered
- **Recursive or eager listing** — rejected: CLAUDE.md §7 requires lazy loading per folder.
- **Debounce without a cap** — rejected (brief `05-filesystemkit.md`): continuous writes would never refresh.
- **`localizedStandardCompare`** — rejected (review 05, F1): it depends on the machine locale (§8).
- **Perf test always on** — rejected: creating 50k files backs up fseventsd and 2 watcher tests time out at 5 s.

## Consequences
### Positive
- Opening a large folder costs one level at a time; 50k entries list in about 0.59 s (Debug).
- FS events reach the tree and the git panel in about 0.3 s in the integration test.
### Negative
- The 800 ms coalescing cap has no deterministic test (it would need an injected clock).
- A worktree or submodule whose `.git` is a *file* produces no git-metadata events.
- Directory URLs in events end with `/`; consumers must compare standardized URLs.
- Not run on macOS 14.
- Bulk file creation (for example `npm install`) can delay FSEvents delivery by seconds (observed risk).
### Follow-ups
- Step 8: an isolated `make perf` target for the 50k listing.
- Step 8: measure FS-event latency in the running app during bulk file creation.
- Add a clock seam if the tree feels laggy (review 05).

## Evidence
- FileSystemKit: 35 tests in 7 suites, run twice by the Lead (review `05-filesystemkit.md`).
- 50k listing, Debug, under the 1 s budget:
  - Supervisor: min 0.584 s, median 0.588 s, max 0.598 s (DECISIONS);
  - Lead: 0.587 / 0.590 / 0.602 s; Peer: 0.579 / 0.583 / 0.585 s (review 05).
- With the perf test enabled, watcher tests timed out in 2 of 4 Peer runs; the Supervisor reproduced 2 failures.
- Cleanup is observable: a lifecycle hook records `[.started, .stopped, .deallocated]` on cancel and on drop.
- 7b latency (`WorkspaceLiveUpdateTests`: real FSEvents, lister, `git status`, `check-ignore` in a temp repo):
  - Lead, 3 runs, medians: create 297 ms, rename 301 ms, delete 316 ms; max 324 ms.
  - Supervisor re-run: 268 / 308 / 285 ms. Peer max 327 ms. Every run asserts ≤ 1.0 s.

## References
- [DECISIONS — Step 5 FileSystemKit accepted](../DECISIONS.md#2026-10-29--step-5-filesystemkit-accepted)
- [DECISIONS — Step 7b file tree + git panel accepted](../DECISIONS.md#2026-10-29--step-7b-file-tree--git-panel-accepted)
- [`docs/slp/STATE.md`](../slp/STATE.md) ("Design choices already made", "7b, FS events", "Step 8")
- Brief/review/report `05-filesystemkit.md` ([review](../slp/reviews/05-filesystemkit.md)); review/report
  `07b-tree-git.md` ([review](../slp/reviews/07b-tree-git.md))
- Commits: `5793136` / `e72cbe7` (step 5), `2bd5d50` / `fec4933` (step 7b)
