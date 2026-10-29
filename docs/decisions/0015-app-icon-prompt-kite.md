# 0015 — App icon: Prompt Kite without tail
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- Kite had no app icon. A Design Lead ran a design-only step in pen.app (brief `design-logo.md`): three distinct
  concepts on a 1024 master (824×824 body, 100 px margin, radius ≈ 185), legible at 32 and 16 px, good on light and
  dark Docks, with a monochrome glyph; no Claude/Anthropic marks or palette, no text.
- Concepts (review `design-logo.md`, after 2 rounds):
  - **Prompt Kite** — white kite with a `>` cut in, `_` cursor tail, sky-blue body (`#86D0F7` → `#2E78D2`);
  - **Facet** — stacked mint chevrons on deep ink;
  - **Glide** — S-curve string and violet kite on warm paper.

## Decision
- **The user chose Prompt Kite with the tail removed entirely** (no string, no `_` cursor bar). The Lead had
  recommended Glide.
- **Source of truth:** `design/kite-logo.pen`, frame "Prompt Kite — final" (`d4TWN`); concept frames kept unchanged.
- **Master 1024:** kite and `>` knockout scaled ×1.08 and re-centred; body is a continuous-corner path
  (r = 185.4), not a plain rounded rect; shadow black 30 %, y 10, blur 24; palette unchanged.
- **Dedicated small masters redrawn on the pixel grid:** 32 px (28 px body, `>` as a 4 px staircase) and 16 px
  (14 px body, no shadow, simplified kite, 2 px-thick `>`).
- **Integration:** `App/Resources/Assets.xcassets/AppIcon.appiconset/` with 10 mac slots (16@1x from the 16 px
  master; 16@2x and 32@1x from the 32 px master; the rest from the 1024 master), and one `project.yml` line
  `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` under `targets.Kite.settings.base`.

## Alternatives considered
- **Glide** — Lead's recommendation (most legible at 16 px, cleanest mono glyph); not chosen by the user.
- **Facet** — risk of reading as a generic "trending up" symbol; not chosen.
- **Prompt Kite with the `_` tail** (the concept) — tail removed by the user.
- **`sips -Z` downscales for 32/16 px** (used for the concept previews) — replaced by hand-redrawn small masters.

## Consequences
### Positive
- The brand anchor (sky-blue squircle, white kite, `>`) is fixed; the UI redesign uses it on Welcome and About only
  (brief `design-ui.md`, see [0016](0016-ui-redesign-via-pen.md)).
- Crisp `>` at 32 and 16 px; clear body edge on light and dark.
### Negative
- The Debug `AppIcon.icns` holds only 16/32/128/256 px variants (actool thinning); `Assets.car` has every size and
  `CFBundleIconName` makes macOS use it. The Release `.icns` was not checked.
- The 16/32 px masters mix a pixel-staircase `>` with an antialiased kite edge (deliberate).
- The 16 px kite is a fatter diamond than the 1024 kite.
- `.pen` files are encrypted; edit only through pen.app or its MCP tools. Pen writes to disk only on File > Save.
### Follow-ups
- Check the Release `.icns`.

## Evidence
- `make generate && make build`: BUILD SUCCEEDED, check-warnings 0 warning lines (review `design-logo.md`).
- Built app: `Contents/Resources/AppIcon.icns` exists; `assetutil --info` shows AppIcon with all 10 renditions in
  `Assets.car`; Info.plist `CFBundleIconFile` / `CFBundleIconName` = AppIcon.
- Lead checked the 1024/128/32/16 previews on `#ECECEC` and `#1E1E1E`; accepted with no fix round.

## References
- [DECISIONS — App icon](../DECISIONS.md#2026-10-29--app-icon)
- Brief [`design-logo.md`](../slp/briefs/design-logo.md), review [`design-logo.md`](../slp/reviews/design-logo.md)
  (sections "Recommendation" and "Final — Prompt Kite, no tail")
- Commits: `8b256df` (three concepts), `e7932a6` (final icon and AppIcon set)
