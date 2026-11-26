# User decisions: Kite Sky; dim-text exception approved
- **Date:** 2026-10-29
- **Author:** User (per the title)

- **Round 4 direction B, "Kite Sky", chosen by the user** (also the Design Lead's and the Supervisor's recommendation).
  Tokens are in `docs/slp/reviews/design-ui.md` "Round 4". ADR 0016 becomes Accepted once applied.
- **APPROVED EXCEPTION (user, SLP rule 4): dim (SGR 2) terminal text** keeps SwiftTerm's 50% background blend.
  - Threshold for dim text on the light terminal: ≥ 3.0 instead of 4.5 (dark stays measured).
  - Numbers at approval time: dim default text 3.77 light / 4.68 dark; dim ANSI 1.95–2.68 light / 2.13–4.68 dark.
  - Non-dim text keeps ≥ 4.5 (ANSI) and ≥ 7 (default).
  - Re-check after the Kite Sky swap. The user may revisit after seeing it live.
