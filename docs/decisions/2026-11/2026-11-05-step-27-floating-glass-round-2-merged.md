# Step 27 Floating Glass round 2 merged
- **Date:** 2026-11-05
- **Author:** Not recorded.

- **Decision:** Merged round 2 (pieces A–E, our own split view, ADR 0035) into main.
- **Supervisor clean gate:** exit 0. App: 1384 tests in 248 suites passed.
- **Deleted step-25 split-view helper suites:** replaced by `WorkspaceColumnsCoordinatorTests`.
  - Mutation proofs: removing retry-until-widened, hold-while-hidden, or the stored width each makes a test fail.
  - Rail scenarios: 20 of 20 runs pass in the full hosted App suite.
- **Fable review:** every screen passes offscreen.
  - Must-do: a live check of vibrancy and shadows. Screen Recording is unavailable, so this is not verified live.
  - Round-3 polish:
    1. the scope pill uses AccentSoft;
    2. the Settings segmented track in light mode;
    3. a constant for the Find popup width, with an 80 pt margin;
    4. the terminal find bar on a card;
    5. the Claude sparkle and the Recents branch;
    6. status letters in the tree;
    7. re-render the expanded rail and the focus ring.
