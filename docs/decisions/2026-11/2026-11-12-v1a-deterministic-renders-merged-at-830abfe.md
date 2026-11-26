# V1a: deterministic renders, merged at `4337c78`
- **Date:** 2026-11-12
- **Author:** Not recorded.

- **Product fix:** Settings text fields (the AI Session command and Keymap search) sometimes kept a height measured with a smaller font and drew the text 2 pt low. They are now an `NSTextField` wrapped for SwiftUI with an explicit height per text size, measured with `NSLayoutManager` (the ADR 0040 pattern). N1c's `remeasure` workaround is removed.
- **Harness fix:** popup and sheet captures wait until no layer still has its appear transform, and popup windows are captured only when two draws 50 ms apart match.
- **Evidence (Lead):** clean gate on `3fd7733`, App 2612 tests; two full renders, 2025 of 2025 identical. Report `docs/slp/reports/V1a-render-determinism.md`.
- **Open (Supervisor):** `e44a-softwrap-min-light` differed once in 7 partial runs, never in a full run. This is editor-only and low priority (the terminal comes first); it is watched in the 1.0.0 renders.
