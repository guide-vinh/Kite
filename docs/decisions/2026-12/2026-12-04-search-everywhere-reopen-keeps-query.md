# Search Everywhere opened again while open keeps the query and only moves the tab
- **Date:** 2026-12-04
- **Author:** Peer (AUDIT3 fixes), under the Supervisor's brief; recorded by the Peer

- **Context:** AUDIT3 SE9: double-⇧ while Search Everywhere was open cleared the typed query, because every opener
  (double-⇧, Go to File ⇧⌘O, Find Action ⇧⌘A) called `SearchEverywhereViewModel.present(_:)`, which resets the field.
  The brief allowed toggling a scope if that was the existing behaviour; it was not (Kite has no "include non-project
  items" scope to toggle).
- **Decision:** `present(_:)` on an open card calls `select(_:)`: the card stays, the query stays, the tab moves to
  the opener's tab (double-⇧ → All, Go to File → Files, Find Action → Actions); the same tab again changes nothing. The
  focus is not handed back and taken again (the card never closes). Test:
  `SearchEverywhereViewModelTests.presentingAgainWhileOpenKeepsTheQuery`.
- **Alternatives considered:** closing the card on a second double-⇧ (a toggle): loses the query too, the defect the
  audit raised. IntelliJ's "include non-project items" toggle: Kite has no such scope; adding one is a feature, not a
  fix.
- **Consequences:** reading the main menu's actions happens only when the card opens, not on a tab move while open (as
  for a click on a tab).
