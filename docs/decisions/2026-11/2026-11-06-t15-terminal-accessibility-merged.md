# T15 terminal accessibility merged
- **Date:** 2026-11-06
- **Author:** Not recorded.

- **Decision:** Merged T15 into main.
  - The terminal grid is now a text-area accessibility element, with a localized label (EN/VI).
  - Line and range queries work, and screen geometry comes from the view only.
  - Change notifications are throttled to at most one per 500 ms, plus one trailing post.
  - New output is announced only while VoiceOver runs and the view is on screen, its window key and the view focused. Announcements are capped at 500 characters, and the user's own typed echo is not announced.
- **Performance:** render perf stays within noise of T17-mem.
- **Supervisor clean gate:** exit 0 (TerminalKit 655, App 1410).
- **Evidence gaps:**
  - No mutation checks were run. The Supervisor requires them in T14's round for the T15 throttle and the announcement gating.
  - The selected text has a `\n` at soft wraps, which Copy does not; this is to be fixed in T14's round.
- **Not verified live:** VoiceOver line navigation on a single element without children.
