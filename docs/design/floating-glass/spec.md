# Kite — Floating Glass: visual design spec (design lead, 2026-11-05)

**Tóm tắt.** Cửa sổ Kite là một *tấm kính trời* (shell): rail và sidebar nằm thẳng trên kính, không có cạnh giữa chúng. Editor và terminal là hai *panel nổi* (bán kính 10, hairline, bóng mềm, rãnh 8 pt). Mọi thứ "đang được chọn" là một *chip nổi* (tab đang mở, pill terminal đang chọn, mục navigator, ô rail đang active, hàng sidebar đang chọn khi sidebar không focus). Chiều sâu — không phải màu — là thứ làm Kite nhận ra được. Mọi màu đến từ `themes.json` (các token sẵn có) cộng 11 token mới trong `tokens.json`, đã đo tương phản cho cả 6 theme, sáng và tối.

Labels: **[yêu cầu]** = from the user's decisions (DECISIONS.md 2026-11-02 → 11-05, the step-27 brief, the Supervisor's message of 2026-11-05) · **[lựa chọn thiết kế]** = my decision · **[chưa rõ]** = open, needs the user.

Mock caveats: Pen has no SF fonts, so **Inter** stands in for SF Pro and **JetBrains Mono** for SF Mono; Lucide icons stand in for SF Symbols (real names in §7). The glass is a flat `ShellBackground` + a `ShellGlow` gradient; the real app uses `NSVisualEffectView` (§3). Numbers in the renders are at 2x (1440 × 900 pt window).

## 0. Files in this folder
| File | What |
|---|---|
| `floating-glass.pen` | Pen document. **Not saved to disk by the tool** (see §13): the file on disk is still the project-rail base it was copied from; the Floating Glass frames live in the open Pen document until the user presses ⌘S there. All PNGs below were exported by the pen tool's own `Export`. |
| `01-window-kite-sky-light.png`, `02-window-kite-sky-dark.png` | Main window, Kite Sky, rail collapsed (the default). |
| `03-window-paper-light.png`, `04-window-fern-dark.png` | The same window in two other themes, from the same token rules. |
| Rail expanded | Rail expanded (212 pt), sidebar focused (accent selection). (mockup removed; see the shipped app) |
| `06-empty-states-light.png`, `07-empty-states-dark.png` | No file open + no terminal + no git repository, in one window. |
| `08-search-everywhere-dark.png`, `09-find-in-files-light.png` | The two popups on the glass/card language. |
| Welcome | Welcome window 740 × 460. (mockup removed; see the shipped app) |
| `12-settings-light.png`, `13-settings-dark.png` | Settings 680 × 520, Appearance pane. |
| `14-components-light.png`, `15-components-dark.png` | Component sheet: every state of every chip. |
| `tokens.py`, `tokens.json`, `contrast.md` | Token derivation (rules in §10), the values in `themes.json` shape, and the 716 measured pairs (§11). `python3 -I docs/design/floating-glass/tokens.py` regenerates both. |
| `review/` | `before-01-window-light.png` (first pass), `r1-*.png` (after round 1), `after-*.png` (final) — see §12. |
| `kite-icon.png` | The app icon used by the Welcome mock (copied from the Round-2 scratchpad). |

## 1. Design language in ten lines
1. **One glass, two sheets.** The window is one translucent shell; the editor and the terminal float on it as two opaque sheets. Nothing else has an edge. [yêu cầu]
2. **Selection is elevation.** Whatever is current is a raised chip (`ChipFill` + `ChipShadow` + `ChipHighlight`); whatever is pressed sinks (no shadow, `PanelStroke`). No underlines, no accent washes on chrome. [yêu cầu] chips / [lựa chọn thiết kế] the sink rule
3. **Four levels, four shadows.** 0 shell → 1 panel → 2 chip → 3 popover. Each level is lighter than the one below and casts a wider, softer shadow (§4). [lựa chọn thiết kế]
4. **A sky at the top.** `ShellGlow` fades from the top edge into `ShellBackground` over 440 pt, so the header, rail and navigator sit in the theme's colour and the lower shell stays neutral. [lựa chọn thiết kế]
5. **Glass lights up, panels dim.** Hover/pressed on the shell are *white* plates (`HoverFill`, `PressedFill`); hover/pressed on a panel are one step *down* (`CardBackground`, `TabStripBackground`). Never a grey slab. [lựa chọn thiết kế]
6. **Colour only in content.** Accent appears in: the active rail bar, the selected navigator glyph, the focused selection, the focus ring, the primary button, the caret. Syntax, ANSI and status colours stay inside the sheets. [lựa chọn thiết kế]
7. **Concentric radii** 12 / 10 / 7 / 6 / 4 (§5). The window corner is 10, panels 10, chips 7, rows 6, keycaps 4, popovers 12.
8. **One icon language:** SF Symbols, regular weight, 13–16 pt, `SecondaryLabel` at rest, `AccentColor` only when "on" (§7). [yêu cầu] (r6 shared change 5)
9. **Two type families, one ramp:** SF Pro 11 / 11.5 / 12 / 12.5 / 13 / 15 / 30; SF Mono from Settings (§6).
10. **Accessibility is the fallback, not an afterthought:** Reduce Transparency → flat `ShellBackground`; Reduce Motion → cross-fades only; High Contrast → no glass, no shadows, crisp 0.45 hairlines and ink plates (§3, §8, §10).

## 2. Layout and grid
Base unit 4 pt; spacing scale 2 / 4 / 6 / 8 / 10 / 12 / 14 / 16 / 20 / 24 (`enum Layout`). [lựa chọn thiết kế] unless marked.

| Item | Value | Label |
|---|---|---|
| Window minimum | 1040 × 640 (collapsed rail), 1200 × 640 with the rail expanded (28b raised it to 800 → re-measure with the 8 pt gutters). | [chưa rõ] exact minimum after the Lead measures |
| Title row | 40 pt. Traffic lights at x 20, y 14, 12 pt dots, 8 pt gap. Nothing else lives in the title row: the editor panel starts at y 8 and its tab band *is* the title area of the content. | [yêu cầu] 40 pt title row (r4) |
| Rail (collapsed) | 52 pt wide, from y 40 to the bottom. Tiles 52 × 40, pitch 44, top padding 8. Footer: 24 pt hairline, three 32 × 32 buttons (`plus`, `clock.arrow.circlepath`, `sidebar.leading`), 10 pt bottom padding. **No rail background and no rail/sidebar edge**: the rail sits on the glass. | [yêu cầu] collapsed, always visible / [lựa chọn thiết kế] no rail fill |
| Rail (expanded) | 212 pt. Header "Projects · 6 open" 22 pt, rows 40 pt radius 9 (avatar 32 r8, name 13, branch 11, trailing glyphs 13 pt, 6 pt gap), footer rows 30 pt. | [yêu cầu] expanded mode (28b) |
| Sidebar | 260 pt (min 220, max 400). Header at y 48: avatar 28 r7 + name 13 semibold + branch line 11 (`arrow.triangle.branch` 11, branch in `AccentText`, `↑2 ↓1` in `SecondaryLabel`). Navigator row at y 94, 26 pt chips, 4 pt gap, x = rail + 8. Section header 22 pt; rows 24 pt, radius 6, indent 14 pt per level, 8 pt side padding. | [yêu cầu] avatar + branch in the header; Files · Changes only |
| Navigator | **Files, Changes (+ count badge). No search item, no search button anywhere in the navigator.** Search is keyboard only: Find in Files ⇧⌘F (JetBrains preset) or ⌘3; Search Everywhere double-⇧. | [yêu cầu] Supervisor, 2026-11-05 |
| Gutters | 8 pt between the sidebar and the editor panel, 8 pt right, 8 pt top, 8 pt bottom, 8 pt between editor and terminal. | [yêu cầu] (direction 1) |
| Editor panel | x = rail + sidebar + 8; width = window − x − 8. Tab band 40 pt (`TabStripBackground`), hairline, breadcrumb 24 pt, hairline, code with 10 pt top padding. Line pitch = editor font size × 1.52 (12.5 → 19). Line-number column 40 pt right-aligned + 22 pt gutter. | [yêu cầu] breadcrumb, Xcode-style tabs restyled as chips |
| Tabs | Chips 28 pt tall, radius 7, padding 10 / 8, icon 14 + 7 gap + title 12.5 + 7 gap + close 11 (or 7 pt dirty dot). 2 pt between chips, first chip at x 8, y 6. Content-sized, min 155, max 220; a title that does not fit is cut at its tail (Supervisor decision 2026-11-09: 155 shows `Sample1.swift`, selected, whole at Medium; 130 read `Sample…` for every sample tab). | [yêu cầu] pills/chips |
| Terminal panel | Height 310 default (user-resizable, min 120). Header 36 pt: pills 24 pt radius 7 at x 8, y 6; `+` 24 × 24; trailing `rectangle.split.2x1` and `rectangle.bottomthird.inset.filled` 15 pt. Content starts at y 36 with 14 pt left and 6 pt top padding. | [yêu cầu] pill terminal tabs |
| Popups | Card 640 wide, radius 12, 120 pt below the window top, centred. Field 50 pt (17 pt text), results rows 36 pt (icon plate 24 r6), match rows 24 pt (mono 12), footer 34 pt on `CardBackground` with keycaps. Scrim `Scrim` over the whole window. | [lựa chọn thiết kế] |
| Welcome | 740 × 460 fixed, hidden title bar. Brand column 424 pt on the glass (icon 104, title 30 bold, tagline 13, version 11, primary button 36 r8 full width, keycap hint). Recents card 300 × 444 at x 432, y 8 (header 38, rows 48 r8, avatar 28 r7, name 13 semibold, path 11, branch 10.5 trailing). | [lựa chọn thiết kế] (CodeEdit study §2.9 metrics, Kite content) |
| Settings | 680 × 520 fixed. Toolbar tabs 44 pt chips (icon 18 + label 11) centred in a 52 pt title area; body = one floating panel (radius 10, padding 18/20) with grouped sections: 11 pt semibold title + `CardBackground` box (radius 8, hairline rows 40 / 48 pt). Theme picker: 6 swatches 52 pt r8 with the accent ring on the current one. | [lựa chọn thiết kế]; the "Transparency" toggle is a proposal [chưa rõ] |
| Empty states | Centred stack: glyph plate 56 (editor) / 48 (terminal, sidebar) r14 / r12 on `CardBackground` with `Separator` stroke, 24 / 22 pt `SecondaryLabel` glyph; title 15 / 14 semibold; one 12.5 pt sentence; then keycap hints or one primary + one secondary button. | [lựa chọn thiết kế] |

## 3. Materials
| Surface | Vibrant (default) | Flat fallback (Reduce Transparency, or the "Transparency" setting off) | High Contrast |
|---|---|---|---|
| **Shell** (window background under rail + sidebar + gutters) | `NSVisualEffectView`, material `.underWindowBackground`, blending `.behindWindow`, state `.followsWindowActiveState`; over it the theme tint `SidebarTint` at `TINT_OPACITY` 0.30 (the existing `Palette.sidebarTintOpacity`), then the **`ShellGlow` gradient** (`ShellGlow` 100 % from y 0 to 28 % of 440 pt, fading to transparent at 440 pt). | Solid `ShellBackground` (= the effective sidebar that `themes.py` already measures: WINDOW + MATERIAL + tint) with the same glow gradient on top. | Solid `SidebarTint` (#FFFFFF / #000000), no glow (`ShellGlow` = `ShellBackground`), material never created. |
| **Editor panel** | Opaque `ContentBackground`. No material: text contrast is measured on a fixed colour. | same | same, `PanelStroke` 0.45 |
| **Tab band** (top 40 pt of the editor panel) | Opaque `TabStripBackground`. | same | same |
| **Terminal panel** | Opaque `TerminalBackground` (SwiftTerm / own terminal draw on a fixed colour). | same | same |
| **Chips** | Opaque `ChipFill` (= `ContentBackground` in light, a lightened band in dark) + 1 pt inner `ChipHighlight` + `ChipShadow`. | same | `ContentBackground` + `Separator` stroke, no shadow |
| **Popovers / Search Everywhere / Find in Files** | Card: opaque `ContentBackground` (not `.popover` material — rows have measured contrast). Scrim: `Scrim`. Rail hover popover keeps `.popover` material (rail spec) — [chưa rõ] unify to the opaque card? | same | same, scrim at 0.30 / 0.60 |
| **Menus** | System `NSMenu`. | — | — |

Rules [lựa chọn thiết kế]:
- Vibrancy is created once, in the window content view (`ProjectWindowContent` / `WorkspaceView` background), **not** per sidebar and per rail; the rail and sidebar views get a `.clear` background so the one shell shows through. The current `SidebarBackground` (`.sidebar` material + tint) becomes the shell.
- `accessibilityDisplayShouldReduceTransparency` is observed live (`NSWorkspace.didChangeAccessibilityDisplayOptionsNotification`); switching replaces the material view with a flat `ShellBackground` fill without relayout.
- Contrast on the shell is measured on **both** `ShellBackground` and the worst-case flattened material (material over a white desktop and over a black desktop), as `tokens.py` does — the same rule as the Lead's `shell.py`.
- The panels are layer-backed with `masksToBounds` for the 10 pt corners; the shadow goes on a sibling layer *below* the panel (not on the clipped layer), so SwiftTerm / the own terminal never render offscreen for the blur.

## 4. Elevation
Two shadows per level (one tight contact shadow + one ambient), all colours from tokens (§10). `enum Elevation`.

| Level | Used by | Light | Dark | Notes |
|---|---|---|---|---|
| 0 shell | window background | — | — | |
| 1 panel, resting | editor / terminal panel without focus, Settings body, Welcome recents card | `ChipShadow` y 1 blur 3 + `PanelShadow` y 4 blur 12 | same tokens (dark alphas) | + 1 pt inner `PanelStroke` |
| 1 panel, focused | the panel with keyboard focus | `ChipShadow` y 1 blur 3 + `PanelShadow` y 10 blur 28 | same | 150 ms transition between resting and focused |
| 2 chip | selected tab, selected pill, selected navigator item, active rail plate, unfocused selected row, secondary button, Settings toolbar tab | `ChipShadow` y 1 blur 2 + inner 1 pt `ChipHighlight` | same | pressed = the chip without its shadow and with `PanelStroke` instead of `ChipHighlight` ("sinks") |
| 3 popover | Search Everywhere, Find in Files, rail popover, quick switcher | `ChipShadow` y 1 blur 3 + `OverlayShadow` y 18 blur 48 | same | + `Scrim` behind the two search popups |
| primary button | `PrimaryButtonFill` | `ChipShadow` y 1 blur 2 | same | pressed = `SelectionFill`, no shadow |

High Contrast: every shadow token has alpha 0, so the levels are carried by `PanelStroke` at 0.45 and the lightness ladder. [lựa chọn thiết kế]

## 5. Radii (concentric)
Outer radius = inner radius + inset. `enum Layout.Radius`. [lựa chọn thiết kế]

| Radius | Used by |
|---|---|
| 12 | popover cards (Search Everywhere, Find in Files, quick switcher), active rail plate (40 pt, around the 8 pt avatar + 4 inset) |
| 10 | window, editor panel, terminal panel, Settings body, Welcome recents card |
| 9 | rail footer buttons (32 × 32), expanded rail rows |
| 8 | avatars 32 pt, Welcome primary button, Settings group boxes, popup result rows, segmented controls, count badges (pill 16 pt) |
| 7 | editor tab chips, terminal pills, navigator chips, buttons 28 pt, avatars 26–28 pt |
| 6 | sidebar rows, icon buttons 24 pt, icon plates 24 pt, Settings segmented inner chips (5) |
| 4 | keycaps, status badges, Claude welcome box, "Find" option toggles (6) |
| 3 | search-hit highlight |
| full | running / dirty / Claude discs |

## 6. Type ramp
SF Pro (`Font.system`) for UI; SF Mono (`.monospaced` design, or the user's font from Settings) for editor and terminal. `enum Typography`. Sizes below are the Medium sidebar setting; Small / Large shift the sidebar rows ±1 pt as today. [lựa chọn thiết kế] unless marked.

| Role | Font | Where |
|---|---|---|
| Welcome title | SF Pro 30 bold, tracking −0.5 | Welcome |
| Pane empty-state title | SF Pro 15 semibold | editor empty state |
| Compact empty-state title | SF Pro 14 semibold | terminal / sidebar empty states |
| Project name | SF Pro 13 semibold | sidebar header, expanded rail (active row), Welcome recents |
| Row | SF Pro 13 regular (500 in the expanded rail) | tree rows, changes rows, popup results, Settings rows, buttons 13 semibold (Welcome) |
| Rail initials | SF Pro 13 semibold white (12 in 26–28 pt avatars) | rail, header, Welcome |
| Tab / navigator / button | SF Pro 12.5; selected tab 500, selected navigator 600, buttons 600 (primary) / 500 (secondary) | editor tabs, navigator chips, buttons, empty-state body |
| Terminal pill | SF Pro 12 (500 when selected) | terminal header |
| Breadcrumb / hints / paths | SF Pro 11.5; last crumb 500 `Label`, others `SecondaryLabel` | breadcrumb, popup subtitles, keycap hints |
| Secondary line | SF Pro 11 (500 for the branch line, 600 for section headers and status letters, 700 for the letters themselves) | branch line, section headers, status letters, recents paths, Settings hints |
| Keycap / badge | SF Pro 10.5 medium (badge count 600) | keycaps, count badges |
| Editor | SF Mono 12.5 (Settings), line pitch ×1.52; line numbers SF Mono 12 `SecondaryLabel` | editor [yêu cầu] font from Settings |
| Terminal | SF Mono 12 (Settings), pitch 18; Claude box title bold | terminal [yêu cầu] font from Settings |
| Popup field | SF Pro 17 regular | Search Everywhere / Find field |
| Settings toolbar tab | SF Pro 11 (600 selected) under an 18 pt glyph | Settings |

## 7. Icons (SF Symbols, `.regular` weight, `.medium` scale unless noted)
Lucide stand-ins in the mocks are listed for traceability. `enum SymbolName`. [lựa chọn thiết kế]; the file-type set follows the CodeEdit study §2.3 [yêu cầu] (r6 shared change 5).

| Use | SF Symbol | Size | Mock stand-in |
|---|---|---|---|
| Navigator Files | `folder` (`folder.fill` when selected) | 13 | folder |
| Navigator Changes | `arrow.triangle.branch` (`.fill` variant n/a → keep regular, accent when selected) | 13 | git-compare |
| Branch line | `arrow.triangle.branch` | 11 | git-branch |
| Not a repository | `folder` | 11 | folder |
| Tree folder | `folder.fill` (`folder` when empty), `AccentColor` | 15 | folder |
| Tree disclosure | `chevron.right` / `chevron.down`, `.semibold`, `SecondaryLabel` | 10 | chevron-right/down |
| Swift file | `swift`, tint `SyntaxString` family (file-type tint role "code") | 15 (tab 14) | file-code |
| Text / markdown / yaml | `doc.text` | 15 | file-text |
| Other file | `doc` | 15 | file |
| Tab close | `xmark`, `.semibold` | 11 | x |
| Dirty | `circle.fill` 7 pt `RailDirty` | 7 | ellipse |
| Split editor | `rectangle.split.2x1` | 15 | columns-2 |
| File info | `info.circle` | 15 | info |
| Breadcrumb separator | `chevron.compact.right`, `.medium` | 9 | chevron-right |
| Terminal new | `plus` | 14 | plus |
| Terminal split / hide | `rectangle.split.2x1`, `rectangle.bottomthird.inset.filled` | 15 | columns-2, panel-bottom |
| Claude session | `sparkle` (`ClaudeBadge`) | 11 (pill), 9 (disc) | sparkle |
| Claude waiting | `bell.fill` | 11 / 9 | bell |
| Terminal bell rang (terminal pill only, after the title; never on the rail) | `bell.fill` (`AccentText`) | 11 | bell |
| Running job | `circle.fill` 7 pt `RunningIndicator` | 7 (9 on the rail) | ellipse |
| Rail footer | `plus`, `clock.arrow.circlepath`, `sidebar.leading` (collapse: `sidebar.left` with `.slash`? → use `rectangle.lefthalf.inset.filled` / `.leading`) | 16 | plus, history, panel-left-open |
| Missing folder | `exclamationmark.triangle.fill` on a `RailDirty` disc | 9 | triangle-alert |
| Search field | `magnifyingglass` | 17 | search |
| Find filters | `line.3.horizontal.decrease` | 12 | list-filter |
| Find options | text buttons "Aa", ".*", "W" in SF Mono 11 semibold | — | — |
| Popup result icons | file symbols above; actions `sidebar.leading`, `arrow.triangle.branch`; settings `gearshape` | 14 in a 24 pt plate | panel-left, git-branch, settings |
| Recents menu | `ellipsis` | 14 | ellipsis |
| Welcome button | `folder` | 15 | folder-open |
| Settings tabs | `slider.horizontal.3`, `paintpalette`, `terminal`, `keyboard` | 18 | settings-2, palette, terminal, keyboard |
| Empty editor / terminal / repo | `doc.text`, `terminal`, `arrow.triangle.branch` | 24 / 22 / 22 | file-text, terminal, git-branch |

Rules: one weight (regular) at rest in `SecondaryLabel`; `AccentColor` + `.fill` variant only for the selected navigator item; file-type tint only on the selected tab of the focused pane and in the tree (CodeEdit rule); inactive window dims all chrome glyphs to 0.5 opacity. [lựa chọn thiết kế]

## 8. Motion
`enum Timing`. Curves are SwiftUI `.easeOut` unless noted. [lựa chọn thiết kế]

| Transition | Duration | Curve | Reduce Motion |
|---|---|---|---|
| Chip moves between tabs / pills (`matchedGeometryEffect`) | 180 ms | easeOut | cross-fade 120 ms, no slide |
| Panel focus (shadow level 1 resting ↔ focused) | 150 ms | easeInOut | instant |
| Hover plate in / out | 120 / 150 ms (existing `Timing.hoverIn/Out`) | easeOut | instant |
| Pressed (chip sinks) | 80 ms | easeOut | instant |
| Popup appear | 160 ms scale 0.98 → 1 + fade; scrim fade 160 ms | easeOut | fade only 120 ms |
| Popup dismiss | 120 ms fade | easeIn | fade 120 ms |
| Rail expand / collapse (52 ↔ 212) | 220 ms | spring (response 0.3, damping 0.9) | instant, cross-fade 120 ms |
| Workspace swap (rail click, step B) | cross-fade 150 ms | easeInOut | same (already a cross-fade) |
| Claude "waiting" bell | one 600 ms pulse (scale 1 → 1.15 → 1) when the state starts | easeInOut | none |
| Terminal bell flash on a pill (`Accent` wash, peak 0.32; at most one per `TerminalKitTiming.bellMinimumInterval`, 1 s; no sound) | 80 ms up, 320 ms down | cubic | no flash, the `bell.fill` mark only |
| Terminal panel maximise / restore | 220 ms | spring as above | instant |
| Shell glow | static (no animation, no parallax) | — | — |

## 9. Component states
Every component is on the sheet (`14-/15-components-*.png`). Tokens in `[]`. "chip" = `ChipFill` + `ChipHighlight` inner 1 pt + `ChipShadow`; "sunk" = `ChipFill` + `PanelStroke` inner 1 pt, no shadow; "focus" = 2 pt `AccentColor` ring outside the shape (system focus-ring behaviour, only with Full Keyboard Access / keyboard navigation). [lựa chọn thiết kế] unless marked.

| Component | Rest | Hover | Selected / on | Pressed | Focus | Disabled / inactive window |
|---|---|---|---|---|---|---|
| Editor tab (on `TabStripBackground`) | icon + title `SecondaryLabel` | `HoverFill` plate (r7), close `xmark` appears | chip; icon in file tint, title `Label` 500, close visible [yêu cầu] | sunk | chip + ring | 0.45 opacity (inactive window: 0.6 selected / 0.4 others) |
| Terminal pill (on `TerminalBackground`) | dot/glyph + title `SecondaryLabel` | `HoverFill` | chip, title `Label` 500 [yêu cầu] | sunk | chip + ring | 0.45 |
| Navigator item (on glass) | glyph + label `SecondaryLabel` 500 | `HoverFill` | chip, glyph `AccentColor`, label `Label` 600, count badge `AccentSoft`/`AccentText` | sunk | chip + ring | 0.5 |
| Rail tile (on glass) [yêu cầu] states from the rail spec | avatar only | `HoverFill` plate r12 | active: `PressedFill` plate + `PanelStroke` + `ChipShadow` + 3 × 20 `AccentColor` bar | `PressedFill` plate, no shadow | plate + ring | missing folder: avatar 0.4 + warning disc |
| Sidebar row (on glass) | `Label`, folder `AccentColor`, file tint | `HoverFill` r6 | focused: `SelectionFill` + white text (status letter white); **unfocused: `PressedFill` chip + `PanelStroke` + `ChipShadow`, `Label` text** (replaces the `SelectionUnfocused` slab) | `PressedFill` | selection + ring | 0.45 |
| Breadcrumb crumb (on panel) | `SecondaryLabel` 11.5, last `Label` 500 | `CardBackground` plate r5 | — | `TabStripBackground` plate | ring | 0.8 (inactive window) |
| Primary button | `PrimaryButtonFill`, white 12.5/600, `ChipShadow` | + 1 pt inner white@0.20 | — | `SelectionFill`, no shadow | ring | 0.4 |
| Secondary button | chip, `Label` 500 | chip with `CardBackground` fill | — | sunk | chip + ring | sunk at 0.45 |
| Icon button 24 × 24 r6 | glyph `SecondaryLabel` 15 | `CardBackground` (panel) / `HoverFill` (glass) | on: `AccentSoft` fill + `AccentText` glyph | `TabStripBackground` | ring | 0.5 |
| Keycap | `CardBackground` + `Separator` stroke r4, 10.5 `SecondaryLabel` 500 | — | — | — | — | — |
| Count badge | `AccentSoft` pill 16 pt, `AccentText` 10.5/600 | — | — | — | — | — |
| Status letter | A `StatusAddedText`, M `RailDirty`, D `StatusDeletedText`, ? `StatusUntrackedText`, 11/700; C white on `StatusConflictedBadge` r4 | — | white on a selected row | — | — | — |
| Claude / running / dirty marks | disc 14 `ClaudeBadge` + white `sparkle`/`bell.fill`; dot 9 `RunningIndicator`; dot 8 `RailDirty` | — | — | — | — | — |
| Search hit | `SunFill` r3 behind SF Mono 12/600 `SunText`; on a selected row white@0.20 + white text | — | — | — | — | — |
| Popup result row 36 r8 | icon plate `CardBackground` r6 | `CardBackground` | `SelectionFill` + white text; subtitle white@0.80; icon plate white@0.20 | — | — | — |
| Segmented control (Settings) | track `HoverFill` + `Separator`; items 11.5 `SecondaryLabel` | — | chip item 600 `Label` | — | ring | 0.5 |
| Toggle | `SelectionUnfocused` track, white knob with `ChipShadow` | — | `AccentColor` track | — | ring | 0.5 |

Hover rule: **glass → white plates (`HoverFill`), panels → one step down (`CardBackground`)**, because a white plate is invisible on a white sheet and an ink plate muddies the glass. `AccentText` never sits on a hover/pressed plate (its own hover is the `AccentSoft` chip) — this is why those pairs are informational in `contrast.md`. [lựa chọn thiết kế]

## 10. New colour tokens
Eleven tokens, derived per theme by `tokens.py` from the committed `themes.json` and written to `tokens.json` in the same shape (`{themeId: {light: {...}, dark: {...}}}`, `#RRGGBB` or `#RRGGBB@alpha`), so `themes.py` can import the rule (as it does `rail.py` / `shell.py`) and `make themes` generates the colorsets. Names follow the existing PascalCase asset names. [lựa chọn thiết kế] except where marked.

Rules (light / dark; HC = High Contrast):
- `ShellBackground` = the effective sidebar (`_sidebarEffective`: WINDOW + MATERIAL + `SidebarTint`@0.30); HC = `SidebarTint`. Same rule as the Lead's `shell.py` except HC. [yêu cầu] flat fallback
- `ShellGlow` = Kite Sky `#CFE4F8` / `#1B3A5C` (the Round-2 mock values, already measured there); other themes = their `HeroTop` (already measured by `themes.py`); HC = `ShellBackground`.
- `PanelStroke` = `Separator` base colour @0.10 / @0.14; HC @0.45.
- `PanelShadow` = `Label` ink @0.10 / black @0.50; `ChipShadow` = ink @0.12 / black @0.45; `OverlayShadow` = ink @0.22 / black @0.65; HC all @0.
- `ChipHighlight` = white @0.60 / @0.07; HC @0.
- `HoverFill` = white @0.55 / @0.05; `PressedFill` = white @0.80 / @0.09; HC light = black @0.12 / @0.18, HC dark = white @0.16 / @0.24.
- `Scrim` = ink @0.20 / black @0.45; HC @0.30 / @0.60.
- `ChipFill` = `ContentBackground` in light and HC; in dark = `TabStripBackground` lightened (lightness only) until chip vs band ≥ 1.25.

| Token | Kite Sky L / D | Graphite L / D | Paper L / D | Fern L / D | Dusk L / D | High Contrast L / D |
|---|---|---|---|---|---|---|
| `ShellBackground` | #EEF1F5 / #20252B | #F0EFF2 / #252526 | #F1EDEA / #252322 | #EDF0EF / #1F2423 | #F2EEF1 / #242125 | #FFFFFF / #000000 |
| `ShellGlow` | #CFE4F8 / #1B3A5C | #E9E9EC / #2B2B30 | #F3E3C8 / #3A2A1A | #D9EDDF / #183526 | #F6DCE7 / #3A1B30 | #FFFFFF / #000000 |
| `PanelStroke` | #14243A@0.10 / #FFFFFF@0.14 | #000000@0.10 / #FFFFFF@0.14 | #3A2A18@0.10 / #FFF2DE@0.14 | #16291D@0.10 / #E8FFF0@0.14 | #2E1A26@0.10 / #FFE8F2@0.14 | #000000@0.45 / #FFFFFF@0.45 |
| `PanelShadow` | #14243A@0.10 / #000000@0.50 | #1D1D1F@0.10 / #000000@0.50 | #2E2418@0.10 / #000000@0.50 | #15291D@0.10 / #000000@0.50 | #2E1A26@0.10 / #000000@0.50 | #000000@0.00 / #000000@0.00 |
| `ChipShadow` | #14243A@0.12 / #000000@0.45 | #1D1D1F@0.12 / #000000@0.45 | #2E2418@0.12 / #000000@0.45 | #15291D@0.12 / #000000@0.45 | #2E1A26@0.12 / #000000@0.45 | #000000@0.00 / #000000@0.00 |
| `ChipHighlight` | #FFFFFF@0.60 / #FFFFFF@0.07 | same | same | same | same | #FFFFFF@0.00 / #FFFFFF@0.00 |
| `OverlayShadow` | #14243A@0.22 / #000000@0.65 | #1D1D1F@0.22 / #000000@0.65 | #2E2418@0.22 / #000000@0.65 | #15291D@0.22 / #000000@0.65 | #2E1A26@0.22 / #000000@0.65 | #000000@0.00 / #000000@0.00 |
| `HoverFill` | #FFFFFF@0.55 / #FFFFFF@0.05 | same | same | same | same | #000000@0.12 / #FFFFFF@0.16 |
| `PressedFill` | #FFFFFF@0.80 / #FFFFFF@0.09 | same | same | same | same | #000000@0.18 / #FFFFFF@0.24 |
| `Scrim` | #14243A@0.20 / #000000@0.45 | #1D1D1F@0.20 / #000000@0.45 | #2E2418@0.20 / #000000@0.45 | #15291D@0.20 / #000000@0.45 | #2E1A26@0.20 / #000000@0.45 | #000000@0.30 / #000000@0.60 |
| `ChipFill` | #FBFDFF / #203853 | #FFFFFF / #343439 | #FCF8F0 / #3B2E22 | #F9FDFA / #203A2D | #FFFBFC / #3E2A3E | #FFFFFF / #000000 |

Existing tokens used unchanged: `ContentBackground` (editor panel), `TabStripBackground` (tab band), `TerminalBackground`, `CardBackground` (panel hover, keycaps, glyph plates, popup footer), `Separator` (hairlines inside panels), `SelectionFill` (focused selection, popup selected row, pressed primary button), `PrimaryButtonFill`, `AccentColor`, `AccentText`, `AccentSoft`, `SunFill`/`SunText` (search hits), `RailDirty` (M letter, dirty dots), `ClaudeBadge`, `RunningIndicator`, `Status*`, `Syntax*`, `EditorSelection`, `RailAvatar*`. **Dropped from the sidebar:** `SelectionUnfocused` (the unfocused selection is a chip now); it stays in the catalog for the Settings toggle track. `RailBackground` / `RailHover` / `RailActive` are no longer drawn (the rail sits on the glass; hover = `HoverFill`, active = `PressedFill`) — keep the tokens until the Lead confirms nothing else reads them. [lựa chọn thiết kế]

## 11. Contrast
Measured by `tokens.py` with `docs/design/themes/wcag.py` (`python3 -I`), WCAG 2.x, every flattened layer rounded like the asset catalog. **716 pairs, 0 failures.** Full table: `contrast.md`. Targets: text ≥ 4.5 (High Contrast ≥ 7.0), non-text ≥ 3.0; "separation" rows are informational.

Pairs checked per theme × mode: Label / Secondary / AccentText / Accent on the flat shell, on the shell glow, on shell+hover, shell+pressed, glow+hover, and on the material flattened over a white and over a black desktop; AccentText on the branch chip; Label / Secondary / AccentText / Accent / Claude badge on `ChipFill`; Label / Secondary on chip+hover; Secondary on the tab band and band+hover; Label / Secondary on terminal and card; white on `SelectionFill`; Label on `SelectionUnfocused`; SunText on SunFill; accent focus ring on chip and terminal; running dot on terminal and chip; Claude badge on terminal and shell; dirty dot on the band.

Minima:
| Theme | Light: text / non-text | Dark: text / non-text |
|---|---|---|
| Kite Sky | **4.56** (white on SelectionFill — existing pair) / **3.45** (Accent on material over black) | **4.62** (Secondary on glow+hover) / **3.82** (Accent on glow+hover) |
| Graphite | 4.61 (white on SelectionFill) / 3.52 (Accent on material over black) | 4.55 (Secondary on chip+hover) / 3.74 (Accent on shell+pressed) |
| Paper | 4.61 / 3.14 (Accent on material over black) | 4.60 (AccentText on branch chip) / 4.20 (Claude badge on chip) |
| Fern | 4.63 / 3.26 | 4.60 / 3.95 |
| Dusk | 4.60 (AccentText on material over black) / 3.41 | 4.60 / 4.19 |
| High Contrast | **7.11** (white on SelectionFill) / 4.06 (dirty dot on band) | **7.17** / 4.71 |

Notes:
- `SelectionFill` vs the shell is 2.91 in Kite Sky dark and 2.93 in HC dark (informational; it is a pre-existing pair of the solid sidebar, and the selected row carries white text at ≥ 4.56). If the Lead wants ≥ 3 for the fill edge, add a 1 pt `PanelStroke` to the focused selection in dark. [chưa rõ]
- Hover/pressed plates under `AccentText` are informational by rule (§9).
- Dark chip vs band separation is 1.25 by construction (`CHIP_SEPARATION`), plus the highlight ring and shadow.

## 12. Self-critique (two rounds, before → after)
Round 1 (`review/before-01-window-light.png` → `review/r1-*.png`):
1. **Glow invisible.** The first shell gradient faded within 340 pt and read as a flat grey-blue. → Glow holds `ShellGlow` for 28 % of 440 pt, then fades; the header, rail and navigator now sit in the sky.
2. **Unfocused selection was a saturated slab** (`SelectionUnfocused` #9DBFE3, r6 critique 8). → Replaced by the raised chip (`PressedFill` + `PanelStroke` + `ChipShadow`); the same chip language as everything else.
3. **Hover plates failed contrast on the glow** (ink@0.06 plates: Secondary 4.41, AccentText 4.14). → Glass highlight plates (white) in both modes; all pairs pass with margin. HC keeps ink plates.
4. **Dark chips were invisible** (`ContentBackground` #18212C on a #16273A band). → New `ChipFill` token: dark = band lightened to ≥ 1.25 (#203853); light unchanged.
5. **Rail footer hairline** used x/y inside a layout (warning). → Wrapped in a padded frame.

Round 2 (`review/r1-*.png` → `review/after-*.png`, same as the numbered PNGs):
6. **Welcome icon cast a square shadow** (shadow on the frame, not the alpha of the icon — the same bug Round 2 had). → Shadow removed; the icon rests directly on the glow.
7. **Settings dark showed light-mode theme swatches.** → Dark swatches use each theme's dark `HeroTop` / `AccentColor`; the mini panel is dark.
8. **Component sheet overflowed its 1440 pt board** (black area on the right) and breadcrumb stages clipped their text. → Board sized to content; breadcrumb stages 310 pt.
9. **Missing Lucide `filter` icon** in Find in Files. → `list-filter` (SF: `line.3.horizontal.decrease`).

Still weak, not fixed: the mock glass is flat (no desktop shows through); the rail avatar and the header avatar both show "Ki" (the user asked for the header avatar; the rail spec dropped it when the rail is visible — see §14 Q1); the Pen file could not be saved by the tool (§13).

## 13. Mock-up limits
- **`floating-glass.pen` on disk is unsaved.** The pen MCP tools have `Export` but no save, and the brief forbids keystrokes/osascript, so the frames exist in the open Pen document only. The user can press ⌘S in Pen on `docs/design/floating-glass/floating-glass.pen` to persist them; every PNG here is exported from that document.
- Fonts and icons are stand-ins (§0). The window is 1440 × 900 pt; renders are @2x.
- The terminal output is static text; the editor sample is the Round-2 `WordCounter.swift`.

## 14. Open questions for the user [chưa rõ]
1. **Avatar twice.** The sidebar header shows the project avatar (your 2026-11-02 choice) while the active rail tile shows the same avatar 40 pt to its left. Keep both (as mocked), or drop the header avatar while the rail is visible (rail spec §1) and keep only name + branch?
2. **Transparency setting.** Should Kite have its own "Transparency" toggle in Settings → Appearance (mocked), or follow only the system's Reduce Transparency?
3. **Rail popover material.** Keep the rail hover popover on `.popover` vibrancy (rail spec) or move it to the opaque card used by Search Everywhere / Find in Files, so all level-3 surfaces look the same?
4. **Selection edge in dark.** Add a 1 pt `PanelStroke` around the focused `SelectionFill` row in dark Kite Sky / HC (fill edge 2.91 / 2.93 vs the shell), or accept the measured white-text contrast as sufficient?
5. **Status letter "M".** The mocks draw M in `RailDirty` amber (there is no `StatusModified*` shared token today). Add `StatusModifiedText` to `SHARED` in `themes.py`, or keep `RailDirty`?

## 15. Decisions and implementation deviations (step 27, 2026-11-05)
Answers to §14:
1. **Q1, user:** no avatar in the sidebar header. It shows the name and the branch line only; the rail shows the
   avatar.
2. **Q2, user:** Kite gets its own "Transparency" toggle in Settings → Appearance, default on. When it is off, the
   flat theme colours are used. The system's Reduce Transparency still forces flat.
3. **Q3, user:** the rail hover popover becomes the opaque level-3 card, the same as Search Everywhere and Find in
   Files. It drops `.popover` vibrancy.
4. **Q4, Supervisor:** yes. A 1 pt `PanelStroke` goes around the focused `SelectionFill` row in Kite Sky dark and in
   High Contrast.
5. **Q5, Supervisor:** yes. A shared `StatusModifiedText` token in `themes.py` `SHARED` replaces `RailDirty` for the M
   letter.

Deviations:
- **Rail column.** The rail is a shell column outside the sidebar | main split, so it stays visible when the sidebar
  is hidden (user decision "collapsed, always visible").
- **Minimum window (§2).** It stays 640×420 instead of 1040×640 (Supervisor, 2026-11-05). The rail (52), the sidebar
  (220) and the main column (300) fit, and the minimum-window tests pass. With the rail expanded, the minimum stays
  800 wide, as step 28b set it.
- **Settings height (§2).** 600 instead of 520: 560 in Fable's piece D review, then 600 in brief 28 fix round 1 so the
  Appearance pane's last row shows without scrolling. At Extra Large it is 794, not the scaled 780, so the
  Terminal pane's last row is whole at the default terminal font size (user decision 2026-11-09). The Terminal and
  Keymap panes may scroll.
- **Settings segmented track (§9).** `TabStripBackground` with a `Separator` edge instead of `HoverFill` (Fable's piece
  D review: the white plate vanished on the white group box).
- **Find in Files popup (§2 "Popups").** It keeps step 25's size (`FindPopupGeometry`, centred) and its read-only
  preview pane under the results, on the level-3 card. The option toggles keep their SF Symbols instead of the text
  buttons "Aa" / ".*" / "W"; their "on" state is the spec's `AccentSoft` plate with an `AccentText` glyph.
- **Popup footers (§2 "Popups").** The key caps list only keys the popups have: ↑↓ Navigate, ↩ Open, and in
  Find in Files ⌘↩ Open and keep. esc is the field row's own cap (mock 08) and not a footer hint (step 31 fix round 1:
  it was shown twice). The mock's "⌘↩ Open to the side", "⇧⇧ Everywhere", "Replace in file" and "Replace
  all" have no action in Kite and are not shown. Go to Line has no footer.
