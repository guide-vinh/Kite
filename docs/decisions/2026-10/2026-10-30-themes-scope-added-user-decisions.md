# Themes: scope added; user decisions
- **Date:** 2026-10-30
- **Author:** Not recorded.

- **Decision (user):** add configurable app themes plus a Settings window (themes were out of the original Phase 1 scope; the user asked for them).
- **Decision (user):** skip pen.dev, whose plan usage limit was reached. Implement directly and review offscreen renders of the real app.
- **Decision (user):** status-letter colours stay shared across themes; five light-mode letters get slightly darker, Kite Sky included (for example Added #1D7633 → #1C7332).
- **Palette source:** the design Lead's measured `themes.json` (6 themes × light/dark, 0 contrast failures). Themes: Kite Sky (default), Graphite, Paper, Fern, Dusk, High Contrast.
- **Also merged:** the step-12 fix for a real race (a stale listing result after a context or option change during the first listing), which was the root cause of the flaky `fileEventRefreshesGitAndOnlyTheAffectedLoadedFolder`; 660 tests.
