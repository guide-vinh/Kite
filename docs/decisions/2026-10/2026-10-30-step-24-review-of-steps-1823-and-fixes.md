# Step 24: review of steps 18–23 and fixes (Supervisor decisions)
- **Date:** 2026-10-30
- **Author:** Supervisor decisions

- **Unicode case-insensitive search (R4):** `LC_ALL=C` stays for every git call (CLAUDE.md §5 is the user's). A
  literal, case-insensitive query with a non-ASCII character is rewritten into a POSIX ERE (`CaseInsensitiveLiteral`)
  instead of `-i`: alternation groups of each character's case variants, in NFC and NFD (bracket classes are
  byte-wise under `LC_ALL=C`, so `[đĐ]` would be wrong). Regex mode is unchanged; its case-insensitivity is ASCII-only
  inside repositories (documented in FR-SEARCH-05 and the regex toggle's help).
  - **ß/ẞ:** `ß` matches `ß`, `ss` and `SS` (Swift's `uppercased()` of `ß` is `SS`); capital `ẞ` (U+1E9E) is not reached
    from `ß`, so a query `ß` does not find `ẞ`, while a query `ẞ` finds all. Mixed-form characters (partly composed)
    are not matched. Accepted as a documented limit.
  - **Whole word:** git's `-w` is ASCII-only under `LC_ALL=C`; rewritten queries are post-filtered by
    `LineMatchLocator` with Unicode boundaries, which now include combining marks (`\p{M}`), so a decomposed letter
    is not split. This also applies to the folder (non-repo) search. Accepted.
- **Output limit (R2):** `ProcessRunner.run(…outputLimit:)`; `git grep` stdout is capped at
  `GitKitLimits.grepMaxOutputBytes` (8 MiB, ≈ 4 KiB per record for the 2,000-result limit). On reaching it git is
  stopped, the incomplete record dropped, and the result marked truncated. Other callers: no limit (unchanged).
- **Secrets in search (R3), strictest option:** content search never reads `.env`, `.env.*`, `*.env`, anything inside
  `.ssh`, `*.keychain`, `*.keychain-db` (`ProjectPathRules.isSensitive`), even with hidden files shown and even when the
  file is open in the editor; hidden files are read only with "show hidden files" on. git gets exclude pathspecs, so
  it never opens them. **Sensitive root:** a project root that itself lies in such a folder (e.g. `~/.ssh`, a folder
  named `x.env`) finds nothing. Accepted.
- **Globs:** include/exclude globs are passed to `git grep` as pathspecs where git's semantics match (step 24 round D;
  see report 24), so a narrow glob does not fill the output budget with lines it would drop.
- **Timing tests (charter b):** timeouts and debounce wait on injected clocks (`ProcessTimer`, `DebounceClock`);
  the real FS-event 1 s budget moved from `make test` to the opt-in `make perf-fs` with the same budget.
- **Layout (charter a):** the main area takes only the height left and clips its bottom, so the tab strip and banners
  stay visible at the minimum window; no min size changed.
