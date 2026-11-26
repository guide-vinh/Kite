# Step 50 X5/X6: Lead decisions
- **Date:** 2026-11-16
- **Author:** Lead (per the title)

- **Agent chevron hides while the tab strip overflows** (x5a blocker, option b). Reason: with the 14 pt chevron the
  minimum window showed one whole pill instead of two (user criterion kept); right-click on the sparkle still opens
  the agent menu.
- **Fit-to-title pills keep a fixed overflow viewport.** At some scroll positions a gap of up to one pill shows
  before »N. Reason: the alternative (viewport sized to the shown pills) moves »N, "+", the sparkle and Maximize
  whenever the scroll position changes; moving targets are interaction defects (UX1).
- **SwiftTerm OSC parser defect kept as a known issue:** an OSC 9 / 777 text whose bytes include 0x80–0x9F at a PTY
  read boundary (U+202E, some Vietnamese letters) ends the OSC early and the signal is lost. Fixing it needs a
  SwiftTerm patch or a Kite-side pre-parser for OSC 9 / 777 (candidate, like the kitty keyboard filter).
