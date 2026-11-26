# Own terminal T1–T3 merged; approved exception for the PTY open lock
- **Date:** 2026-11-05
- **Author:** Not recorded.

- T1 `TerminalCore` target + import lint; T3 UTF-8 decoder and VT500 parser (125+ fixtures, bounded fuzz 4,000 inputs); T2 round A PTY spawn via own C target. SwiftTerm stays the default; the app does not use the new code yet.
- **Approved exception (user):** one process-wide, data-free `pthread_mutex` around `posix_openpt` (macOS kernel race, errno -6), despite CLAUDE.md §3 "no global mutable state". Recorded in ADR 0031 D2.
