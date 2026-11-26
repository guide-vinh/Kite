# Merge the runner gate (CI2) with one runner-only UI wait failure open (Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-24
- **Author:** Supervisor, PO full authority 2026-11-24

- **Context:** CI2's runner run 3 (https://github.com/guide-vinh/Kite/actions/runs/44852787402) passed the blocking
  gate with the same test counts as the local gate. Run 4, after merging main f80f471d
  (https://github.com/guide-vinh/Kite/actions/runs/45285111643), passed every package and 3405 of 3406 App tests;
  `EditorEmptyStateCardTests.theContentHidesUnderTheCardAndReturnsInPlace(card: .discard)` failed on the runner only
  ("not back after the .discard card"). It passes in every local gate, and CI2 changes no app code.
- **Decision:** merge CI2 into main now. The local gate stays the merge gate; the runner gate is the default way for
  Leads to gate without loading this Mac. The UI wait test goes to POL1 (which already works on the editor empty state)
  to make its wait event-driven, never a longer timeout.
- **Alternatives considered:** keep CI2 unmerged until the runner is fully green (blocks every Lead from using the
  runner for a test that CI2 did not touch); mark the test runner-skipped (hides a possible real race).
- **Consequences:** until POL1 lands, a runner gate can fail on that one test; Leads treat that single failure as
  known and say so in their hand-back.
