# Kite — Project quick switcher ⌃⌘P (design spec, step 31, 2026-11-06)

**Tóm tắt.** ⌃⌘P mở một thẻ popup cùng họ với Quick Open: ô nhập, hai mục (dự án đang mở, rồi dự án gần đây chưa mở),
chân thẻ với key cap. ↑↓ chọn, ↩ chuyển sang dự án đang mở hoặc mở dự án gần đây, esc đóng, gõ để lọc. Dự án hiện
tại đứng cuối mục đang mở, nên ⌃⌘P rồi ↩ quay về dự án trước. Thư mục mất vẫn hiện, chỉ bị xóa khi người dùng làm rõ.

Labels: **[requirement]** = from the step-31 brief and the user's fixed decisions · **[design choice]** = this spec's
decision. Source: the rail's quick switcher render (mockup removed; see the shipped app), the rail spec (§1 "Quick switcher",
§4), the shipped `QuickOpenCard` family (Floating Glass spec §2 "Popups", §4 level 3, §5 radius 12). Where the render
and the shipped card differ, the shipped card wins [requirement]. Every size below is a `ScalableLength` or a
`FontToken` (ADR 0036); the exact names are in `tokens.md`.

## 1. Card: render 05 vs shipped vs chosen
| Item | Render 05 | Shipped card | Chosen |
|---|---|---|---|
| Width | 600 | `quickOpenWidth` 640 | 640 [requirement] |
| Top offset / radius / shadows | 120 / 12 / — | 120 / `Radius.popover` 12 / level 3 (`OverlayShadow` + `ChipShadow`), 1 pt `PanelStroke` | shipped |
| Scrim | black 25 % | `Scrim` token | shipped |
| Field | 48, 17 pt text, magnifier | `quickOpenFieldHeight` 50, 17 pt, `PopupFieldRow` with its esc cap | shipped; glyph `SymbolName.search`; placeholder "Switch to project…" |
| Row | 44, avatar 28 r7, two lines | 36, one line, 24 pt icon plate | **44, two lines, avatar 28 r7** (new `projectSwitcherRowHeight`; the avatar set of `RecentProjectRowView`) [design choice] |
| Selection | accent plate, ~8 pt inset | `PopupSelectionPlate` (`SelectionFill`, `Radius.group` 8, inset `popupRowInset` 8) | shipped |
| Section header | ~11 semibold secondary | Search Everywhere: `sectionHeader` 11 semibold, 24 pt, inset 16 | shipped |
| Footer | 36 | `popupFooterHeight` 34 on `CardBackground`, `KeyCapView` + 11.5 hint | shipped |
| List height | — | 10 × 36 + 2 × 8 inset | **same pixel budget** (≈ 8 switcher rows + headers before scrolling), no new constant [design choice] |
| Trailing status | dirty dot, terminal, **bell**, ⌥⌘N | — | dirty dot, the terminal dot (a ring when selected; `apple.terminal` before UX2-15), `sparkle` (the expanded rail's `ProjectRailRowGlyphs`), then ⌥⌘N. No bell [requirement] |
| Footer keys | ↩ Switch, ⌘↩ New Window, ⌘⌫ Close, esc | ↑↓ ↩ esc | ↑↓, ↩, plus ⌘⌫ Remove on a recent (§4). **esc is the field row's cap only** (Floating Glass mock 08), not a footer hint. ⌘↩ and ⌘⌫ Close are rail step B [requirement] |

## 2. Rows
- **Open project** (44 pt): avatar 28 r7 (initials 12 semibold white); name 13 medium (`railRowName`), **semibold for
  the current project** (`railRowNameCurrent`) followed by the tag "current" in 11 regular secondary, baseline-aligned
  (render 05) [design choice]; second line 11 secondary: `~`-abbreviated path (middle-truncated), then the
  `projectRail.row.separator` string " · " (it carries one space on each side; **no extra gap token before or
  after it**, so the dot sits evenly), then the branch (tail-truncated at `recentBranchMaxWidth`); branch omitted
  when unknown. Trailing: the rail's glyphs (13 pt, 6 pt apart, only those
  that apply), then the ⌥⌘N text of the project's slot in `callout` secondary, as Search Everywhere's action rows show
  a key; hidden when the slot has no key [design choice]. ⌥⌘9 is the last project, as on the rail.
- **Recent project**: same row; second line is the path only. No branch: the switcher makes no git call for recents
  (Welcome's branch loader is not reused here) [design choice].
- **Missing folder** (`RecentProjectItem.isAvailable == false`): `RecentProjectRowView`'s look with one change —
  avatar at `missingProjectOpacity` 0.4 with the warning badge `exclamationmark.triangle` (bold 8 in a 14 pt disc) at
  its bottom-trailing corner; **the name in `SecondaryLabel` at full opacity** (not dimmed); "Folder not found" in
  `SunText` at full strength instead of the path [requirement: readable, never auto-removed]. The row stays in the
  Recent section at its position. Round-1 measurement (`wcag.py`): `Label` @ 0.4 on `ContentBackground` is 2.36–2.85
  in light and 3.30–3.66 in dark, under the 4.5 text target, and the name is the only thing that says *which* project
  is missing; `SecondaryLabel` is 6.31–14.45 there and still reads as inactive. The avatar at 0.4 is 1.33–1.90 against
  the card and its initials 1.27–3.60, but it is decorative (`accessibilityHidden`), and the badge and the
  "Folder not found" line carry the state, so 0.4 is kept [design choice]. Welcome's missing row keeps the same rule: the
  avatar is dimmed and the name is `SecondaryLabel` at full opacity.
- **Selected plate**: every foreground becomes `onSelection` (white): texts, the "current" tag, the ⌥⌘N text, the
  three status glyphs (they are told apart by shape, as the rail spec §1 says) and, on a missing row, the badge glyph
  and "Folder not found"; the badge disc takes `SelectionFill` so it still reads as a cut-out; the missing avatar
  stays at 0.4 (1.15–1.35 against the plate: it reads as an empty outlined box with the badge, which is the intent)
  [design choice]. Reason: `RailDirty`, `RunningIndicator`, `ClaudeBadge` and `SunText` are 1.0–3.4:1 on
  `SelectionFill` in every theme (measured with `docs/design/themes/wcag.py`); white is 4.56–7.17:1, already in the
  guard ("White on SelectionFill").
- **Avatar ring on the selected plate** [design choice, round 1]: every selected row's avatar gets a 1 pt
  `OnSelection` ring at full opacity, drawn as an inner `strokeBorder` of the avatar's shape (`Radius.smallAvatar`,
  width `Layout.panelStrokeWidth`, not scaled, the same stroke the rail's current plate uses). Reason: in every
  theme one avatar fill sits at 1.00–1.07:1 against that theme's `SelectionFill` (Sky in most, Fern in Kite Sky dark,
  Graphite in High Contrast dark), so the avatar vanishes on the plate — not a Kite Sky problem only. Full white is
  4.56–7.17 against every `SelectionFill` and 4.86–7.04 against every avatar fill (the existing "White initials on
  RailAvatar*" pairs); 0.8 would give 3.48–5.18 and 0.7 fails Dusk light at 2.98, so the opacity is 1. All selected
  rows get it, for one consistent selected look and because every theme needs it somewhere. No ring when not selected.
- **Matched characters** (with a query): bold in `AccentText` in name and path, white on the selected plate, as Quick
  Open. No hover plate; a click confirms the row (Quick Open behaviour).
- **Extra Large (×1.3)**: card 832, row 57, avatar 36, name 17 / second line 14.5, header 31, field 65, footer 44. The
  name + path column keeps ≥ 560 pt with all three glyphs, "⌥⌘2" and the "current" tag present, so a 40-character
  name and a `~/Documents/GitHub/…` path still show without touching the glyphs. The footer shows at most three
  hints; the widest Vietnamese set ("Di chuyển", "Mở", "Xóa khỏi danh sách") needs ≈ 430 pt at Extra Large and fits
  in 832 − 2 × 21.

## 3. Order, selection, filter
- **Empty query** [requirement]: Open section = open projects most recently activated first, **current last**;
  projects never activated in this run follow in rail order. Recent section = the recents list order (most recent
  first) minus the open ones. **Initial selection = the first row that is not the current project**, so ⌃⌘P ↩ returns
  to the previous project; with one open project and recents, that is the first recent; with nothing else, the
  current row [design choice].
- **With a query**: fuzzy match (`FuzzyMatcher`) on the name and the `~`-path; the sections are kept, **best match
  first inside each section**; the current project stays in the Open section by score, still tagged. Typing resets the
  selection to the first row [design choice]. The missing rows match too (they are readable, not hidden).
- ↑↓ stop at the ends (no wrap, as Quick Open) [design choice]. Selection can land on a missing row (keyboard removal
  and VoiceOver need it) [design choice]. When rows change under the selection (a folder check lands, a removal) the
  selection follows the row's id, else clamps.

## 4. Sections, states, keys
- **Headers** (EN / VI): "Open Projects" / "Dự án đang mở"; "Recent Projects" / "Dự án gần đây" (the rail footer's
  string). A header shows iff its section has at least one row, with or without a query, so nothing jumps while
  typing [design choice]. Render 05's "· most recent first" / "· not open" suffixes are dropped.
- **Only one project open, no recents**: the Open header and the single current row, selected; ↩ and esc both dismiss.
  No extra message [design choice].
- **No matches**: the field, then the 40 pt message line "No matches" (`quickOpen.noMatches`, reused), the footer stays.
- **Folder check pending** [requirement]: rows appear at once with the last known availability (`isAvailable` starts
  `true`); `present` starts the re-check; a result that changes a row re-draws that row in place, no animation, no move,
  no section change. A slow or unmounted path must not delay any row (see the report's note on the sequential check).
- **↩**: open project → dismiss, then bring its window forward (`switchTo`); recent → dismiss, then the rail's
  `openRecent` path; current → dismiss only; missing → nothing happens, the card stays [requirement].
- **Removing a recent** [design choice]: an explicit user action, two ways, both on recent rows only (available or
  missing): the row's context menu "Remove from Recent Projects" (`recents.remove`, as Welcome) and **⌘⌫ while the
  query is empty** (with a query ⌘⌫ keeps its text meaning, delete to the start). No confirmation: it drops one list
  entry, like Welcome's row menu and the rail's "Clear Menu". The row disappears, the selection moves to the next row,
  the header hides when the section empties. Nothing is removed by ↩, by a failed open or by the folder check.
- **esc / click on the scrim / ⌃⌘P again**: dismiss; keyboard focus goes back to the previous responder.

## 5. Footer hints by selection
| Selected | Hints (keys in `KeyCapView`) |
|---|---|
| open, not current | ↑↓ Navigate · ↩ Switch |
| current | ↑↓ Navigate |
| recent (available) | ↑↓ Navigate · ↩ Open · ⌘⌫ Remove (empty query only) |
| missing | ↑↓ Navigate · ⌘⌫ Remove (empty query only) |

esc is not a footer hint: its key cap lives in the field row (`PopupFieldRow`), as Floating Glass mock 08 shows.
Order is fixed so only the ↩ label and the ⌘⌫ hint change. Strings (EN / VI): Navigate "Navigate" / "Di chuyển",
Open "Open" / "Mở" (the existing `popup.footer.*`); new: Switch "Switch" / "Chuyển"; Remove "Remove" /
"Xóa khỏi danh sách".

## 6. Strings (all new keys in `Localizable.xcstrings`, EN / VI)
| Key (suggested) | EN | VI |
|---|---|---|
| `projectSwitcher.placeholder` | Switch to project… | Chuyển sang dự án… |
| `projectSwitcher.accessibility.field` | Switch Project | Chuyển dự án |
| `projectSwitcher.section.open` | Open Projects | Dự án đang mở |
| `projectSwitcher.section.recent` | Recent Projects | Dự án gần đây |
| `projectSwitcher.row.current` | current | hiện tại |
| `projectSwitcher.footer.switch` | Switch | Chuyển |
| `projectSwitcher.footer.remove` | Remove | Xóa khỏi danh sách |
| `projectSwitcher.accessibility.recent %@ %@` | %1$@, recent project, %2$@ | %1$@, dự án gần đây, %2$@ |
| `projectSwitcher.accessibility.missing %@ %@` | %1$@, folder not found, %2$@ | %1$@, không tìm thấy thư mục, %2$@ |
| `projectSwitcher.accessibility.openHint` | Opens this project | Mở dự án này |
| Reused | `quickOpen.noMatches`, `recents.remove`, `recents.missing`, `popup.footer.navigate/open`, `projectRail.row.separator`, `projectRail.tile.hint`, `projectRail.popover.current`, `projectRail.accessibility.*` | |

The menu / action title "Switch Project…" / "Chuyển dự án…" lives in `Settings.xcstrings` (brief §1).

## 7. Accessibility and motion
- Field: label "Switch Project". Headers: `.isHeader`. Footer and key caps: hidden (the field's keys are announced).
- Row, open: label = name; value = `ProjectRailAccessibility.value(for:isCurrent:)` ("current project, branch main,
  3 uncommitted changes, terminal running, Claude running") plus the ⌥⌘N text when bound; hint "Switches to this
  project" (current: "Current project"); traits button, selected when selected.
- Row, recent: label "«name», recent project, «~path»"; hint "Opens this project"; traits button (+ selected).
- Row, missing: label "«name», folder not found, «~path»"; **no button trait**, selected trait when selected; custom
  action "Remove from Recent Projects".
- Reduce Motion: nothing beyond `QuickOpenCard`'s fade-only appear/dismiss. Selection moves, availability changes and
  removals are instant in both modes [design choice].
