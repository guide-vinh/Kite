# T17 terminal performance merged
- **Date:** 2026-11-06
- **Author:** Not recorded.

- **Decision:** Merged T17 (B1–B5) into main. Every ADR 0031 D10 target is met in Release (Lead's 3 runs; table in `docs/slp/reviews/T17-performance.md`):
  - core throughput: 167 MB/s plain, 56 MB/s mixed;
  - `cat` 50 MB: 0.73 s;
  - longest main-thread stall: 30 ms or less;
  - keystroke to glyph: p99 1.9 ms;
  - one-line scroll: 0.9 ms, redrawing only the changed rows;
  - scrollback, every cell styled: 31 MiB;
  - idle CPU: 0.08 %;
  - new tab: 5.8 ms on the main thread.
- **Supervisor clean gate:** exit 0.

  | Package | Tests |
  |---|---|
  | TerminalKit | 598 |
  | TerminalCore | 538 |
  | App | 1410 |

- **Not verified live:** the IOSurface layer contents (orientation, colours, live resize).
- **Follow-up required before T15:** IOSurface memory (up to 3 surfaces, about 76 MB per view at 200×60 @2×).
  - Hidden or background tabs must release their surfaces.
  - Measure with `make perf-memory`.
