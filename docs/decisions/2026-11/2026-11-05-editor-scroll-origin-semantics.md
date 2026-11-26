# Editor scroll origin semantics (step 27 C-F1)
- **Date:** 2026-11-05
- **Author:** Not recorded.

- `EditorViewState.scrollOrigin` now stores the offset from the clip view's leading origin (the gutter ruler makes that origin −39 pt), and restores with x constrained. Fixes a race (2–7 of 30 windows, any theme) where a tab left before its first layout restored (0,0) and hid ~4 characters under the gutter. Stored x in old saved state is reinterpreted as an offset; no migration needed (restores to the leading edge).
