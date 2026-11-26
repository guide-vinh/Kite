# Step 50 X4a: VS16 widens, Menlo in the symbol cascade, no colour emoji for one-cell symbols (Peer choices)
- **Date:** 2026-11-16
- **Author:** Peer choices

- **VS16 widens (supersedes ADR 0031 D4's "VS16 does not widen").** On the Kite engine U+FE0F after a one-cell
  scalar with the Emoji property makes it 2 cells (`UnicodeWidthTable.narrowEmoji`, generated from Unicode 15.0.0
  `emoji-data.txt`), only when the next column is on the row; at the last column it stays 1, as in SwiftTerm. VS15
  never changes a width. Reason: Ink's string-width and SwiftTerm count `☑️` as 2; box borders moved (FR-TERM-50).
- **Menlo second in the cascade** (`TerminalKitDefaults.monospacedSymbolFontName`, after the cell-fitted STIX entry,
  before Apple Symbols and Zapf Dingbats), both engines. Reason: Menlo's dingbats and `●` fit a terminal cell in every
  face; Zapf Dingbats' and Apple Symbols' are 1–2 pt wider (FR-TERM-51). Chosen over a scaled Zapf entry (smaller,
  lower glyphs) and per-glyph scaling (Kite engine only).
- **No colour emoji for a one-cell symbol (Kite engine).** When CoreText's fallback is a colour font and the scalar is
  one cell wide, the first non-colour font of the face's default cascade draws it (`⏺` from STIX Two Math). Wide
  emoji and VS16 clusters keep the emoji font.
- **Left as known issues (SwiftTerm, system font only):** italic dingbats and bold/italic `⎿`; SwiftTerm's
  `FontSet.init` (`MacTerminalView.swift`, v1.19.0) derives those faces with `NSFontManager.convert`, which drops the
  cascade, and the faces cannot be set from outside without patching SwiftTerm.
