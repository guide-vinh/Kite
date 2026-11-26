# Menu bar branch placement details (S52 Peer 4, accepted by the Lead)
- **Date:** 2026-11-24
- **Author:** Peer 4 proposed, Lead S52-2 accepted after the renders.

- **Who:** Peer 4 proposed, Lead S52-2 accepted after the renders.
- **Context:** the Supervisor's decision above left the header branch's colour, cap and the cut-or-hide point open.
- **Decision:** the header's branch uses the header's `SecondaryLabel` (one quiet line); it is capped at 160 pt and cut
  at its end; on a row (header-less group only) the branch keeps `AccentText`, is cut while ≥ 40 pt is left and hidden
  below that, after the activity text has its full width.
- **Alternatives considered:** `AccentText` in the header (pulls the eye from the rows); no cap (a long branch fills
  the header); `ViewThatFits` (all or nothing); no minimum (a stray "f…").
- **Consequences:** long branches cut at the same point in every header; on a very crowded header-less row the branch
  disappears visually, VoiceOver still says it.
