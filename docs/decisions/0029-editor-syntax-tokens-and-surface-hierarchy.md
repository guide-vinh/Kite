# 0029 — Editor syntax tokens and the direction-A surface hierarchy
- **Status:** Accepted (pending Supervisor review)
- **Date:** 2026-11-02

## Context
- UI round 6 critique (`../slp/reviews/design-ui-r6.md`): (1) every surface was the same pale blue / navy, with no
  hierarchy; (2) Kite Sky's warm `#FFFDF9` content and warm comment clashed with its cool chrome; (3) the editor's
  syntax colours were terminal ANSI slots held to the terminal's 7:1 rule, so code looked nearly monochrome.
- User decision 2026-11-02 (`../DECISIONS.md`): direction A "Native Pro" plus B details, and separate syntax colour
  tokens. Brief `../slp/briefs/27-ui-r6.md`, Round 1 (tokens only; no layout).
- ADR 0024: every colour is a namespaced asset colour generated from `docs/design/themes/themes.py` → `themes.json`
  → `make themes`.

## Decision
- **Editor tokens per theme (light + dark):** `SyntaxKeyword`, `SyntaxString`, `SyntaxType`, `SyntaxFunction`,
  `SyntaxNumber`, `SyntaxComment` and `EditorSelection`. `SyntaxComment` replaces `EditorComment` (removed, with
  `ColorAssetName.editorComment` and `Palette.editorComment`). Themed tokens per theme: 46 (30 + 16 ANSI).
- **The editor no longer reads the terminal theme.** `EditorPaletteMapping`: background and gutter =
  `ContentBackground`; foreground, punctuation, current line number = `Label`; line numbers = `SecondaryLabel`;
  current line = `AccentSoft`; selection = `EditorSelection`; insertion point = `AccentColor`; roles = `Syntax*`.
- **Solver (`docs/design/themes/surfaces.py`, imported by `themes.py`), lightness only (hue/saturation kept):**
  - Syntax seeds = direction A's solved values for every theme; `SyntaxComment` seed = A's comment saturation and
    lightness with the theme `SidebarTint` hue; a near-neutral tint (chroma 1–3, Graphite) keeps A's comment
    unchanged (its own cool hue ≈ 208°, no lavender cast); neutral when the tint has no hue (High Contrast). Each
    role is tuned to 4.5:1 (High Contrast 7:1) on the editor, the current-line band and the selection; the comment
    is also kept ≥ 2:1 from `Label` (muted, the existing `EditorPaletteTests` guard).
  - `EditorSelection` = the theme accent at the highest alpha from 0.24 (light) / 0.32 (dark) down in 0.01 steps at
    which `Label`, `SecondaryLabel` and the muted comment keep their target, and always above `AccentSoft`'s alpha.
  - Surfaces (direction A): tab strip / title row ≥ 1.06 from content (darker in light, lighter in dark); effective
    sidebar (WINDOW + MATERIAL + tint) ≥ 1.04; terminal ≥ 1.03 and darker than the editor (High Contrast keeps
    terminal = content and separates by its hairline). Hairlines ink@0.12 light / @0.10 dark (High Contrast 0.45).
  - Sidebar tint opacity 0.6 → 0.3 (`TINT_OPACITY`, `Palette.sidebarTintOpacity`).
  - Temperature rule: each surface token and `SyntaxComment` with chroma ≥ 4 has a hue within 30° of the theme's
    `SidebarTint` hue (`SyntaxComment` under a near-neutral tint: within 30° of A's comment hue). Kite Sky light
    content → `#FBFDFF`, Fern light content → `#F9FDFA`.
- **Guards, in both places:** `themes.py` `pairs()` (FAILS must be 0) and Swift tests on the real asset colours
  (`EditorPaletteTests`, `EditorContrastPairs` with the selection surface and the insertion point,
  `SurfaceHierarchyTests` for separations, ordering and temperature). All existing thresholds unchanged.

## Alternatives
- **Keep ANSI-derived syntax colours** — rejected: the terminal's 7:1 rule forces dark, low-chroma tones (critique 3)
  and ties the editor to the terminal theme.
- **Reuse `TerminalSelection` for the editor selection** — rejected: it keeps a terminal dependency in the editor; a
  separate token lets the solver pick an alpha that keeps editor text readable.
- **Hand-picked syntax colours per theme** — rejected: not measured; the solver gives one method for six themes.
- **Separations by hand-edited surface values** — rejected: the solver keeps each theme's hue and moves lightness
  only, and re-solves every dependent text pair (`fix_secondary`, accent text, ANSI) on the new surfaces.

## Consequences
- Code is readable at 4.5:1 (High Contrast 7:1) with brighter syntax colours; the terminal keeps its 7:1 palette.
- Dark-mode tab strips are now lighter than the editor in every theme; some text-on-tab-strip ratios drop (still
  above target; report 27 lists every pair that moved by > 0.5).
- `EditorKit` has no attribute role, so `SyntaxAttribute` (in the r6 mock) is not a token yet.
- Real sidebar vibrancy varies with the wallpaper; the guard measures the flattened approximation
  (r6 "Won't map cleanly" 1).
