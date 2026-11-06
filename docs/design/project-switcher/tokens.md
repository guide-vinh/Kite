# Project quick switcher — tokens (step 31)

Every value is a `ScalableLength` (lengths, rounded to whole points by `UIScale`) or a `FontToken` (text, rounded to
0.5 pt) unless listed under "Not scaled" (ADR 0036). Names are the shipped constants; "new" marks the only additions,
to go in `App/Constants/Layout+ProjectSwitcher.swift`.

## Card (reuse `QuickOpenCard`, `PopupFieldRow`, `PopupFooterView`)
| Token | Value (Medium) | Role |
|---|---|---|
| `Layout.quickOpenWidth` | 640 | card width |
| `Layout.popupTopFromWindowTop`, `Layout.quickOpenTopInset` | 120, 120 − 40 | card top (not scaled, by design) |
| `Layout.Radius.popover` | 12 | card radius (not scaled) |
| `Layout.panelStrokeWidth`, `Layout.hairlineWidth` | 1 | card edge, field/footer hairlines (not scaled) |
| `Elevation.popover`, `Elevation.panelContact` | — | the two shadows |
| `Layout.quickOpenFieldHeight`, `Layout.quickOpenFieldFontSize` | 50, 17 | field row, field text (the AppKit field scales it itself) |
| `Typography.popupFieldGlyph` | 17 | `SymbolName.search` glyph |
| `Layout.quickOpenMessageHeight`, `Typography.callout` | 40, callout | "No matches" line |
| `Layout.quickOpenRowHeight` × `Layout.quickOpenVisibleRows` + 2 × `Layout.popupRowInset` | 36 × 10 + 16 | the list's max height (same budget as Quick Open; no new constant) |
| `Layout.popupFooterHeight`, `Layout.popupFooterHintGap`, `Layout.emptyStateHintGap` | 34, 16, 6 | footer, gap between hints, key cap to label |
| `Typography.keyCapGlyph`, `Typography.keyCapHint` | 10.5 medium, 11.5 | key cap text, hint label |
| `Layout.keyCapHorizontalPadding`, `Layout.keyCapVerticalPadding`, `Layout.Radius.keyCap` | 5, 2, 4 | `KeyCapView` |
| `Layout.spacingXLarge`, `Layout.spacingMedium` | 16, 8 | field row side padding and inner gap |
| `Layout.popupAppearScale`, `Timing.popupAppear`, `Timing.popupDismiss`, `Timing.crossFade` | 0.98, 160 ms, 120 ms, 120 ms | `Motion.popupAppear` / `popupDismiss` (unchanged) |

## Section header (as `SearchEverywhereResults.header`)
| Token | Value | Role |
|---|---|---|
| `Layout.searchEverywhereSectionHeaderHeight` | 24 | header row |
| `Layout.popupRowContentInset` | 16 | header text inset |
| `Typography.sectionHeader` | 11 semibold | header text, `SecondaryLabel` |

## Row
| Token | Value | Role |
|---|---|---|
| **new** `Layout.projectSwitcherRowHeight` | 44 | two-line row (render 05) |
| `Layout.popupRowInset`, `Layout.Radius.group` | 8, 8 | `PopupSelectionPlate` inset and radius |
| `Layout.popupRowContentInset` | 16 | row content side padding |
| `Layout.recentAvatarSize`, `Layout.Radius.smallAvatar`, `Typography.recentInitials` | 28, 7, 12 semibold | `ProjectRailAvatarView` as in `RecentProjectRowView` |
| `Layout.recentRowAvatarGap` | 10 | avatar → texts |
| `Layout.recentRowLineGap` | 1 | name → second line |
| `Typography.railRowName`, `Typography.railRowNameCurrent` | 13 medium, 13 semibold | name; current project's name |
| `Typography.railRowDetail` | 11 | "current" tag, path · branch line, "Folder not found" |
| `Layout.rowInnerSpacing` | 6 | name → "current" tag |
| `Layout.recentBranchMaxWidth` | 110 | branch's widest share. The " · " between path and branch is the `projectRail.row.separator` string in an `HStack(spacing: 0)`: its own spaces are the whole gap; `recentBranchGap` is **not** used (it made the gap after the dot wider than before it) |
| `Layout.panelStrokeWidth`, `Layout.Radius.smallAvatar` | 1 (not scaled), 7 | the selected row's avatar ring: inner `strokeBorder` in `OnSelection` at full opacity, on every selected row |
| `Layout.projectRailRowGlyphsGap` | 6 | texts → status glyphs |
| `Layout.projectRailRowGlyphSize`, `Layout.projectRailRowGlyphSpacing`, `Layout.projectRailRowDirtyDotSize` | 13, 6, 8 | `ProjectRailRowGlyphs` (needs an additive "on selection" tint parameter) |
| `Layout.spacingMedium` | 8 | glyphs → ⌥⌘N text |
| `Typography.callout` | callout | ⌥⌘N text (Search Everywhere's shortcut column) |
| `Layout.missingBadgeSize`, `Layout.missingBadgeGlyphSize`, `Typography.missingBadge` | 14, 8, bold 8 | warning badge, `SymbolName.missingMarker` |
| `Layout.missingProjectOpacity`, `Layout.fullOpacity` | 0.4, 1 | missing avatar only (both plates); the missing name is `SecondaryLabel` at full opacity, `OnSelection` when selected |

## Colours — **no new colour**
`Label`, `SecondaryLabel` (also the missing row's name), `AccentText` (matches), `OnSelection` (white, every
foreground on the selected plate, and the selected avatar's 1 pt ring), `SelectionFill` (plate, and the missing
badge's disc on the selected row), `SunText` ("Folder not found", badge glyph when not selected), `ContentBackground`
(card, badge disc when not selected), `CardBackground` (footer, key caps), `Separator` (hairlines, key cap edge),
`PanelStroke`, `ChipShadow`, `OverlayShadow`, `Scrim`, `RailDirty`, `RunningIndicator`, `ClaudeBadge` (glyphs when
not selected), `RailAvatar*` via `palette.avatar(_:)`.

Guard pairs: already measured — White on SelectionFill (4.56–7.17; also the ring against the plate), White initials
on RailAvatar* (4.86–7.04; also the ring against every avatar fill), SunText on content (5.79–13.92), Secondary on
card, Label on card, AccentText on content. To add to the guard (brief "Done when"): `RailDirty`, `RunningIndicator`
and `ClaudeBadge` on `ContentBackground`, non-text 3:1 — measured 3.99–10.39 in all six themes, light and dark, so no
token moves. Not used on the selected plate: those three and `SunText` are 1.0–3.4:1 on `SelectionFill`, which is why
the selected row paints them `OnSelection`. Why the ring: each theme has one avatar fill at 1.00–1.07 against its
`SelectionFill`; ring opacities 0.8 (3.48–5.18) and 0.7 (2.98 in Dusk light) were rejected for full white.

## Symbols
`SymbolName.search` (field), `SymbolName.railTerminal`, `SymbolName.claudeSparkle`, `SymbolName.missingMarker`,
`SymbolName.branch` is not used (the branch is text after " · ").

## Keys
`Shortcut.displayText` for ↑↓, ↩, ⌘⌫ (`PopupFooterHint`; esc is the field row's cap, not a footer hint); the
⌥⌘N text from `keymap.shortcut(for: .goToProject(slot:))`, as `ProjectRailPopoverView`; ⌃⌘P itself in
`ShortcutRegistry` (both presets).

## Not scaled
Card top offset, radii, hairlines, shadows, the 0.98 appear scale, opacities.
