# UX1/UX2 review fixes (`docs/slp/reports/UX1-fixes.md` §7)
- **Date:** 2026-11-16
- **Author:** Not recorded.

- **Disabled switches (B-m6).** A switch disabled by another setting shows off, with a visible neutral track, whatever
  value is stored. The stored value is kept and comes back when the row is enabled again. The disabled stepper row
  dims its value too.
- **Mark resolved (B-m7).** While conflict markers remain in the file on disk, Mark resolved (the header chip and the
  row action alike) asks "Mark resolved anyway?" instead of being disabled, so a file that really contains
  marker-like lines can still be marked.
- **Hidden projects never take the keyboard (A-M1/M2).** A card field, a queued tool-window move or ⌘T, and the
  terminal or list focus takers act only in the shown project. On return, an open card gets the keyboard back.
- **Get Info (A-M3).** The card closes when its project hides or when a card opens; Esc goes to the card.
- **Deferred:** A-m9 (pause hidden terminals' display links: measure two busy projects live first), B-m9 (sidebar
  rule from the terminal font setting), B-m12 (truncation reader cost: measure first), `HostingWindowFactory`
  teardown (it would drop closed test windows' controllers; it changes every hosted test, so it is left for a
  separate step).
