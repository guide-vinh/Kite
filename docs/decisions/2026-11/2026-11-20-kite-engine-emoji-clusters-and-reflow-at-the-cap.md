# Kite engine emoji clusters and reflow at the cap (KE-C; Lead decisions)
- **Date:** 2026-11-20
- **Author:** KE-C; Lead decisions

- **A skin tone (U+1F3FB–1F3FF, `Emoji_Modifier`) joins the cell before it when that cell's last scalar is an
  `Emoji_Modifier_Base`** (also inside a ZWJ sequence); after a one-cell base (`☝🏽`) it widens the cell to 2 under the
  VS16 conditions. Otherwise it takes a 2-column cell of its own (`a🏽` = 1 + 2). **A regional indicator joins a cell
  that holds exactly one regional indicator**, so a pair is one 2-column flag and a lone one stays 2 columns. Keycaps,
  ZWJ, VS16 and combining marks are unchanged. Reason: Ink's string-width, which Claude Code and Codex use to lay out
  their boxes, counts each of these as 2 columns. SwiftTerm 1.19 differs on `☝🏽` (1 column) and `a🏽` (joins); the
  Kite engine follows string-width there (`EmojiClusterParityTests`). Data from the committed `emoji-data.txt` only.
- **Reflow at the scrollback cap is unchanged**: both engines cap physical rows and give identical lines on the same
  bytes (120 → 80 → 120, `ReflowCapParityTests`); narrowing drops the oldest logical lines, widening does not bring them
  back. T17's "10 000 → 6 652" counted physical rows and is no loss against SwiftTerm.
