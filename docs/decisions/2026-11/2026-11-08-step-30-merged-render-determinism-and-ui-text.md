# Step 30 merged: render determinism and UI text size, pass with exceptions
- **Date:** 2026-11-08
- **Author:** Not recorded.

- **Result accepted by the user as "pass with exceptions"; the target of 0 differing files was not met.** Merge `8a37f3c`.
- **Exception 1 (user, 2026-11-08):** 119 Medium files differ from every run of a main that differs from itself on 390 of 1719.
  On those files it is not proven that step 30 leaves the UI unchanged. List `docs/slp/decisions-inbox/30-accepted-119.txt`.
- **Exception 2 (user, 2026-11-08):** two partly drawn frames in 17 full branch runs, one file each, cause unknown:
  `discard-tracked-paper-extraLarge-light` (round 5) and `k-fif-popup-highContrast-dark` (round 2, window black from the
  top-left). On the merged tree: 1 in 7 runs. Five further runs were clean, which does not clear it. Whether it is the product
  or the harness is unknown. Full render runs keep counting it. Report `docs/slp/reports/30-partial-frame-rate.md`.
- **Decision:** text size stays as specified; Small differs from Medium mainly by layout. `.controlSize` not applied (ADR 0036 Q3).
- **Not verified:** Vietnamese merge pill is arithmetic only; no render shows the compact three-digit badge row.
- **Supervisor clean gate on main `8a37f3c`:** exit 0. App 2150, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 217,
  FileSystemKit 160, CoreKit 93, ProcessKit 74. 0 restarts. Evidence `build/evidence/30/` (ignored).
