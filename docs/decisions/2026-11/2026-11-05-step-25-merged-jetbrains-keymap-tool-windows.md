# Step 25 merged: JetBrains keymap, tool windows, Search Everywhere, Find in Files popup
- **Date:** 2026-11-05
- **Author:** Not recorded.

- Presets JetBrains (macOS, default) and Kite classic (Settings → Keymap); ⌥⌘1…9 go to project in both. Line actions, Replace, Go to Line, Recent Files; tool windows (⌘1 Files, ⌘9 Changes, ⌥F12 terminal); Search Everywhere (double-⇧); Find in Files as a popup (⇧⌘F / ⌘3); sidebar Search segment removed (user). ADRs 0030, 0033, 0034.
- Product races fixed on the way: ⌘= alias dropped during key search (A1-2), divider move clamped at minimum width (M2-1), hidden sidebar column briefly un-collapsed (M2-2).
- Supervisor gate on merged main: exit 0 — 2,639 tests (App 1255, TerminalKit 369, TerminalCore 387, EditorKit 162).
- Open: no live checks; ⌘3 still titled "Search Tool Window" in Keymap; popup close does not restore text-field focus; rail hides with the sidebar (owned by step 27).
