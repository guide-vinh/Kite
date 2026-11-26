# T18 terminal hardening merged
- **Date:** 2026-11-06
- **Author:** Not recorded.

- **Decision:** Merged T18 and its fix round 4 into main. Every TE-SEC item is Verified; see `docs/slp/reviews/T18-hardening.md`.
  - The independent reviewer found no High findings.
  - 3 Medium and 8 Low findings were fixed, each with a regression test and a mutation check:
    - a feed parse slice of 16 KiB plus a work bound (worst lock hold dropped from 9.2 s to about 14 ms);
    - URL trimming made linear;
    - a reflow line cap;
    - a cap on waiting replies;
    - log labels;
    - sanitised spawn-failure text and process names;
    - a PTY size clamp;
    - safe accessibility ranges.
- **Supervisor-approved choices:**
  - REP in insert mode is capped at 5 screens of work.
  - The lint forbids initialisers called with `contentsOf:`.
  - An internal pasteboard seam was added (default `.general`).
  - The bell rate limit is N/A until Q10.
- **Fuzz:** 10 minutes, 9.0 M inputs, 0 crashes and 0 hangs. D10 perf targets still hold.
- **The first gate on main failed under load 21.** Six real-PTY session tests and one long-fuzz wall-time assertion failed. Both were test bugs:
  - the wall-clock waits expired while the main actor was backlogged by other suites;
  - the fuzz watchdog measured thread scheduling, not the runner.

  The waits are now event-based (`ObservedChange`) with a 1-minute suite time limit. Proof: 10 of 10 runs pass at load 33–133, against 0 of 3 before the fix.
- **Supervisor clean gate after the fix:** exit 0. TerminalKit 680, TerminalCore 572, App 1410.
