# Kite: Project Rail (design spec, 2026-11-03)

**Tóm tắt.** Một cột "project rail" hẹp ở mép trái cửa sổ. Mỗi project đang mở là một ô avatar (chữ viết tắt + màu cố định) có badge trạng thái. Bấm vào ô là chuyển project. Có bản thu gọn (52 pt), bản mở rộng (212 pt, hiện tên) và chế độ ẩn. Phím tắt: ⌥⌘1…9, ⌘\` / ⌘⇧\` và quick switcher ⌃⌘P. Kiến trúc đề xuất: **Option 2, một cửa sổ chứa nhiều workspace, có tear-off ra cửa sổ mới**. Làm theo hai bước: trước hết ship UI rail với hành vi của Option 1.

Labels: **[yêu cầu]** = from the user's ask · **[lựa chọn thiết kế]** = my design decision · **[chưa rõ]** = open, needs the user or a check.

S = `/private/tmp/claude-501/-Users-<user>-Documents-GitHub-Kite/9ae9dd18-8aa2-4dac-bad4-1f73055000aa/scratchpad/ui/project-rail`

## Files
- Pen source: `S/project-rail.pen`. It was started from a copy of `round6/repo/design/kite-ui.pen`, and the old frames were removed from that copy. The original file is untouched.
- Renders (@2x): `S/00-components-states.png`, `S/01-collapsed-light.png`, `S/02-collapsed-dark.png`,
  `S/03-expanded-light.png`, `S/04-hover-contextmenu-light.png`, `S/05-quick-switcher-dark.png`,
  `S/06-architecture-options.png`.
- Before-fix renders for the self-critique: `S/review/before-*.png`.
- Base look: round 6 direction **A "Native Pro"**, using its Kite Sky light/dark slots from `round6/palettes.json`. It keeps the 40 pt title row with Xcode-style tabs, the 26 pt jump bar and the 36 pt terminal header with pill tabs. The sidebar header has the name and a branch chip, with a navigator icon row below it (from the round 2 plan).
- Mock caveats: Inter and JetBrains Mono stand in for SF Pro and SF Mono, because Pen has no SF fonts. Lucide icons stand in for SF Symbols. The real SF Symbol names are listed below.

## 1. Layout and metrics
| Item | Value | Label |
|---|---|---|
| Rail position | Far left, under the 40 pt title row. The traffic lights stay where they are, in the title row above the rail and sidebar. | [yêu cầu] far left / [lựa chọn thiết kế] start the rail under the title row |
| Why under the title row | The traffic-light cluster runs from x 20 to 72 pt. That is wider than a 52 pt rail, so a full-height rail would cut through it. | [lựa chọn thiết kế] |
| Collapsed width | **52 pt**, plus a 1 pt hairline (`Separator`) on its right edge | [yêu cầu] 44–52 |
| Expanded width | **212 pt**. User-resizable from 160 to 280. Dragging the edge below 120 snaps back to collapsed. | [yêu cầu] ~200 / [lựa chọn thiết kế] |
| Rail fill | New token `RailBackground`: light #E1E1E7, dark #232327 (one step deeper than SidebarTint #E8E8ED / #2B2B30) | [lựa chọn thiết kế] |
| Tile (hit area) | 52 × 40. Pitch 44 (4 pt gap). Padding 8 pt at the top, 10 pt at the bottom. | [lựa chọn thiết kế] |
| Avatar | 32 × 32, radius 8 (continuous). Initials are 13 pt semibold white. | [yêu cầu] avatar + initials |
| Plate (hover / active background) | 40 × 40, radius 12 (concentric: 8 + 4 inset), x 6 | [lựa chọn thiết kế] |
| Active indicator | 3 × 20 bar flush with the rail's left edge, radius 0/2/2/0, `AccentColor`. Plus the plate in `RailActive` (light #D2DCEB, dark #29364A). | [yêu cầu] active indicator |
| Expanded row | 200 × 40 plate. Avatar 32, gap 10. Name is 13 medium (semibold when active). Branch line is 11 regular `SecondaryLabel`. Trailing status glyphs are 13 pt, 6 pt apart. | [lựa chọn thiết kế] |
| Footer (collapsed) | Hairline 24 pt wide. Three 32 × 32 icon buttons (16 pt glyph): Open Folder, Recent Projects, Expand Rail. | [yêu cầu] "+" and recent menu |
| Footer (expanded) | 30 pt rows: glyph 16 + label 13 + trailing key/chevron (12, secondary) | [lựa chọn thiết kế] |
| Expanded header | "Projects" (11 semibold secondary) on the left, "6 open" (11) on the right | [lựa chọn thiết kế] |
| Sidebar header when the rail is visible | Project name (13 semibold) and branch chip only. Round 2's avatar is dropped here because the rail already shows it, and comes back when the rail is hidden. | [lựa chọn thiết kế] |
| Popover (hover hint) | 290 wide, radius 10, padding 12/14, opaque `ContentBackground` with the 1 pt `PanelStroke` and a window shadow, no arrow (report R1, 2026-11-15; Q3 had already replaced the `.popover` material). Placed 8 pt right of the rail, top-aligned with the tile. | [yêu cầu] hover popover |
| Quick switcher | 600 wide, radius 12, 120 pt below the window top. Field 48 pt (17 pt text). Rows 44 pt (avatar 28, radius 7). Footer hints 36 pt. Scrim black at 25 %. | [yêu cầu] quick switcher |
| Context menu | Plain `NSMenu` (system metrics) | [yêu cầu] |

### Avatar colours (stable per project)
- Seven fills taken from the theme accent families. Each one is fixed per project and gives ≥ 4.5:1 for the white initials:
  `sky #1872CC` (4.86), `fern #1F7A4B` (5.32), `paper #A8521F` (5.40), `dusk #B0386A` (5.80), `violet #6B4FBB` (6.07), `teal #0F7280` (5.62), `graphite #5A5F6B` (6.39). [yêu cầu] stable colour from the accent palette.
- The same fills are used in light and dark mode, so a project is recognisable in both. [lựa chọn thiết kế]
- The colour is `hash(canonical path) % 7`. The user can override it in the context menu (Color ▸), and the override is stored per path. [lựa chọn thiết kế]
- Initials are two characters: the first letter of each of the first two words, splitting on `-`, `_`, space and camelCase (maple-web → MW, SwiftTerm → ST, api-gateway → AG). A single word gives the first two letters (Kite → KI, dotfiles → DO); initials are always uppercase (UX2-17). [lựa chọn thiết kế]
- [chưa rõ] Should the user be able to pick a custom image or emoji, or edit the initials? This is not designed yet.

### Badges (collapsed rail)
| Status | Position / form | Token (light / dark) | Non-text contrast on the rail |
|---|---|---|---|
| Claude Code session running | Top-right. 14 pt disc with a white `sparkle` glyph. | `ClaudeBadge` #C15F3C / #D97757 | 3.24 / 5.02 |
| Claude waiting for the user (permission prompt or a question) | Same disc with a `bell.fill` glyph, plus one slow pulse when the state starts (no pulse with Reduce Motion) | same | same |
| Terminal process running (a foreground job other than the shell) | Bottom-right. 9 pt dot. | `RunningIndicator` #248A3D / #30D158 | 3.38 / 7.74 |
| Uncommitted changes (git dirty) | Bottom-left. 8 pt dot. | `RailDirty` #B25E00 / #E0A03A | 3.59 / 6.90 |

- All badges have a 2 pt outer ring in the colour behind them (`RailBackground`, or `RailActive` / `RailHover` when the plate is shown), so they look cut out of the tile. [yêu cầu] small badges / [lựa chọn thiết kế] the form
- Badges are told apart by **position, size and glyph**, not by colour alone. [lựa chọn thiết kế]
- In the expanded rail and the quick switcher, the badges become trailing glyphs: dirty dot, the terminal dot (the tile's 9 pt `RunningIndicator` dot, a ring on a selected plate; it was `apple.terminal` before UX2-15, so one state had two symbols), `sparkle` / `bell.fill`. The hover hint's "Terminal running" line uses the same dot.

## 2. States
| State | Visual | Label |
|---|---|---|
| Default | No plate. The avatar is always in full colour (projects are never dimmed). | [lựa chọn thiết kế] |
| Hover | Plate `RailHover` (light #D1D1D8, dark #313137), 120 ms fade. The popover appears after 0.5 s of rest on the tile (moving across tiles shows none). It never takes the pointer, a click or the keyboard, and it goes at once when the pointer leaves the tile or presses it; after a press it stays hidden until the pointer leaves. The tile has no tooltip (the popover names every state). (Report R1, 2026-11-15: the old popover took the first click.) | [yêu cầu] |
| Pressed | Plate `SelectionUnfocused`. The switch happens on mouse-up. | [lựa chọn thiết kế] |
| Active | Accent bar plus the `RailActive` plate. Name is semibold in the expanded rail. | [yêu cầu] |
| Keyboard focus | 2 pt `AccentColor` ring on the plate (system focus-ring style) | [lựa chọn thiết kế] |
| Dragging | Tile lifted to 1.06× with a shadow (y 4, blur 10, 25 %). A 32 × 2 accent insertion line shows the drop slot, and the other tiles slide apart (180 ms). | [yêu cầu] drag to reorder |
| Missing folder (moved or deleted) | Avatar at 40 % opacity with an `exclamationmark.triangle.fill` badge. Clicking it offers Locate… or Remove. | [lựa chọn thiết kế], not drawn |
| Many projects (overflow) | The rail shows the first tiles in rail order that fit whole (never a tile cut by the edge), the footer stays pinned, and under the tiles a "+N" control (collapsed: the count in a 32 × 32 footer button; expanded: "N more projects") counts every other open project and opens the project switcher (UX2-16, Lead review; `ProjectRailOverflowTests`). The rail no longer scrolls. | [lựa chọn thiết kế], not drawn |

## 3. Interactions
- **Click a tile:** switch to that project. [yêu cầu]
  - Option 2: swap the workspace in place.
  - Option 1: bring that window to the front at the same frame.
- **Click the active tile:** does nothing. [lựa chọn thiết kế]
- **⌘-click a tile:** open that project in a new window (Option 2 tear-off). [lựa chọn thiết kế]
- **Hover popover** (screen 04) shows:
  - name, path (with `~` abbreviated), branch with ahead/behind, and one line per live status ("12 uncommitted changes", "Claude is waiting for your answer · 4 min", "No terminal running");
  - the shortcut as key caps.

  [yêu cầu] name, path, branch / [lựa chọn thiết kế] the status lines
- **Footer "+":** opens the system folder picker (same as ⌘O). The new project is added at the end of the rail and becomes active. [yêu cầu]
- **Footer "Recent" (`clock.arrow.circlepath`):** a menu of recent projects that are not open (same source as the Welcome recents), followed by "Clear Menu". [yêu cầu]
- **Drag to reorder:** the order is persisted. ⌥⌘N follows the rail order. A tile dragged off the rail does not close the project (that is too easy to do by accident). [yêu cầu] / [lựa chọn thiết kế]
- **Context menu** (screen 04): [yêu cầu] Reveal in Finder, Close Project, Remove from Rail / [lựa chọn thiết kế] the rest
  - Switch to «name» (⌥⌘N)
  - Open in New Window
  - Reveal in Finder
  - Copy Path
  - Open in Terminal
  - Color ▸
  - Move Up / Move Down (a keyboard alternative to dragging)
  - Close Project…
  - Remove from Rail
- **Close Project…** asks for confirmation when a terminal job or a Claude session is still running. Kite already has a termination dialog for this; reuse it. Unsaved editors go through the existing Unsaved Changes dialog.
- **Close Project vs Remove from Rail.**
  - Close Project closes the workspace, so its terminals stop.
  - Remove from Rail is offered only for projects that are pinned but not open. For an open project it is the same as Close.
  - [chưa rõ] Does the user want "pinned" projects that stay on the rail when closed (Slack-style), or a rail that shows open projects only? The mocks show open projects only.
- **Expand / collapse:** footer button, or drag the rail edge. The state is remembered per window. [yêu cầu] / [lựa chọn thiết kế]
- **Hide:**
  - View ▸ Hide Project Rail, or right-click an empty part of the rail ▸ Hide Project Rail.
  - Setting "Show project rail: Always / When 2 or more projects are open (default) / Never".
  - When the rail is hidden, ⌃⌘P and ⌥⌘N still work, and the sidebar header gets its avatar back.

  [yêu cầu] a way to hide / [lựa chọn thiết kế] the details

## 4. Keyboard shortcuts
The existing Kite map (`App/Shortcuts/ShortcutRegistry.swift` in the round 6 copy) uses: ⌘O, ⌘T, ⌘W, ⌘S, ⌘P, ⌘F, ⌘G, ⇧⌘G, ⌘E, ⇧⌘F, ⇧⌘] / ⇧⌘[, **⌃Tab / ⌃⇧Tab** (editor tabs), and code-font size keys.

| Action | Shortcut | Why | Label |
|---|---|---|---|
| Go to project 1…8 on the rail | **⌥⌘1 … ⌥⌘8** | ⌘1…9 are JetBrains tool windows. ⌃1…9 are JetBrains "Go to bookmark" and Mission Control "Switch to Desktop N". Menu key equivalents reach the menu before the terminal, so the shell never sees them. | [lựa chọn thiết kế] |
| Go to the last project | **⌥⌘9** | Same as Safari's ⌘9 | [lựa chọn thiết kế] |
| Next / previous project in rail order | **⌘\` / ⌘⇧\`** | Same keys the user already presses, and JetBrains' "Next Project Window" uses them too. In Option 2 they no longer cycle windows, so they become project switching. | [lựa chọn thiết kế] |
| Quick switcher | **⌃⌘P** "Switch Project…" | ⌃Tab is taken by editor tabs, and ⌥⌘P is JetBrains "Introduce Parameter". The switcher lists projects most-recent first with the current one last, so ⌃⌘P then ↩ jumps back to the previous project. Type to filter. ↩ switches, ⌘↩ opens in a new window, ⌘⌫ closes the project, esc dismisses. | [lựa chọn thiết kế] |
| Hide rail | No default key, menu item only | To avoid new conflicts | [lựa chọn thiết kế] |

- [chưa rõ] Check ⌃⌘P and ⌥⌘1…9 against the exact JetBrains macOS keymap that Kite is adopting. I could not read that keymap file, because the main repo is blocked and the round 6 copy has no JetBrains table.
- [chưa rõ] Should a held ⌘ with repeated \` show the switcher overlay (⌘Tab-style)? It is possible, but it means overriding the system ⌘\` behaviour.

## 5. Accessibility
- **VoiceOver: rail.** `accessibilityElement` group, role list, label "Projects".
- **VoiceOver: each tile.** Role button, label `"<name>"`.
  - Value is built from the live state, for example "current project, branch main, 12 uncommitted changes, terminal running, Claude waiting for your answer".
  - Hint "Switches to this project".
  - Custom actions mirror the context menu: Reveal in Finder, Close Project, Move Up, Move Down.
  - The badges are not separate elements.
- **VoiceOver: changes.** A Claude state change ("Claude is waiting in maple-web") posts an `NSAccessibility` announcement only for non-active projects, at most once per state change. [lựa chọn thiết kế]
- **Keyboard focus.** The rail is in the key-view loop when Full Keyboard Access is on.
  - ↑ / ↓ move focus, Space or ↩ activates, VO-Shift-M opens the menu, and ⌥⌘↑ / ⌥⌘↓ reorder.
  - The focus ring is drawn on the plate.
- **Reduce Motion.** No plate fade, no "needs you" pulse, no slide animation when reordering, and a cross-fade (not a slide) when the workspace swaps.
- **Contrast** (measured with the WCAG formula in `S/cr.py`, same maths as `docs/design/themes/wcag.py`). All new text is ≥ 4.5:1:
  - Label on rail: 12.92 (light) / 13.27 (dark)
  - Secondary on rail: 5.69 / 6.10
  - Secondary on the hover plate: 4.88 / 5.03
  - Secondary on the active plate: 5.36 / 4.75
  - Accent text on the branch chip: 5.17 / 5.46
  - White on avatars: 4.86 to 6.39
  - White on selection: 5.66 / 4.67
  - Line numbers (`Tertiary`): 5.30 / 5.12
  - Non-text badges and the active bar are ≥ 3:1: accent bar 3.86 / 5.18, badges as in the table in section 1.
- **Not colour alone.** Every status also has a position, a shape or glyph, and text (in the popover and VoiceOver).

## 6. Architecture: Option 1 vs Option 2 (screen 06)
| | Option 1: rail in every window | Option 2: single window, workspaces swap |
|---|---|---|
| Speed of a switch | Fast in a normal window (order front plus frame sync). In **full screen**, each project is its own Space, so every click plays the Space swipe (~0.5 s), which is the slowness the user wants gone. | Instant: one view swap, no window-server work. |
| Looks "in place" | Faked. Every move or resize must be copied to all windows. Windows on other displays or Spaces jump, and front-ordering can flash. | Real. |
| Terminals / Claude sessions | Stay alive (the windows are only behind). | Stay alive. PTYs keep reading output, and hidden SwiftTerm views stop drawing. |
| Memory | N windows, the same as today | About the same as today with N windows open (all workspaces live). Idle editors could be suspended later. |
| Multi-monitor / side by side | Free | Needs "Open in New Window" (tear-off): a second host window. |
| ⌘\` | Keeps cycling windows | Free to mean next/previous project |
| Spaces / Mission Control | One tile per project | One Kite tile (more per tear-off) |
| Cost | Low. Today's `ProjectWindowPresenter`, close guard and per-window menus stay. | High. Window-scoped things become workspace-scoped: title, `WindowCloseGuard`, unsaved dialog, menu routing, `WindowChrome`, state restoration. |

**Recommendation: Option 2 with tear-off.** [lựa chọn thiết kế]
- It is the only option that is truly instant in full screen, and it does what the user asked ("click to switch fast").
- It keeps every project's terminals and Claude sessions running.
- It gives ⌘\` a useful meaning again.

Rollout:
1. **Step 1:** ship the rail UI (this spec) on today's windows with Option 1 behaviour. This is cheap and lets the user try the rail.
2. **Step 2:** move workspaces into one host window. ⌘-click and "Open in New Window" create extra hosts. All hosts share one rail model; clicking a project that lives in another host focuses that host.

[chưa rõ] I could not size the Step 2 refactor, because the main repo is not readable. I only saw the round 6 copy of `App/Views/Window/*`.

## 7. Self-critique (before → after)
Renders were exported from Pen, read back and fixed.
1. **Tree names wrapped.** "CodeEditorView.swif / t" broke onto two lines, and after the first fix the M / A letters were clipped.
   - Before: `S/review/before-01-collapsed-light.png`, `before-02-collapsed-dark.png`.
   - After: indent 14 pt per level, name fills the row, status letter at the trailing edge.
2. **Grey halo on the active tile.** The badge cut-out rings were rail-grey over the blue active plate. Fix: a solid `RailActive` token, with the rings using the same token.
3. **Broken Claude welcome box.** It was drawn with box characters, and the corners did not join. It is now a 1 pt stroked frame.
4. **Expanded row overflow.** The "Kite" row's branch line ran into the status glyphs. Fix: the branch line shows the branch only, and the change count moves to the popover.
5. **Invisible hover plate.** At #D6D6DD the hover plate was almost the same as the rail (≈1.1:1). It is darker now, and the state strips were made taller so plate and rail are visibly different.
6. **"Claude needs you" looked like "dirty".** Both were amber. It now uses the Claude colour with a bell glyph.
7. **Contrast.** Line numbers were 3.43:1 (light) and 3.25:1 (dark); Secondary on the hover plate was 4.24; accent text on the branch chip was 4.41. The tokens were raised: `Secondary` #55555A, `Tertiary` #6B6B70 / #8F8F97, `AccentText` #0A55AE. All of these now pass 4.5.
8. **Popover dot misaligned.** The popover's dirty icon was a hollow ring, and its text did not line up with the other rows. It is now a filled 8 pt dot in a 13 pt box.
   - Before: `S/review/before-04-hover-contextmenu.png`.
9. **Wrong keyboard key in a caption.** The context-menu caption named a made-up key ("⌘⇧/"). It now says VO-Shift-M.
10. **Empty space on the architecture board.** About 250 pt was empty, so the board now fits its content.

Known mock limits (not bugs): fonts and icons are stand-ins; the terminal output is static; the scrim in screen 05 is 25 % black.

## 8. Open questions for the user [chưa rõ]
1. **Architecture.** Do you agree with Option 2 (one window) plus tear-off, rolled out in two steps? Or do you often put two projects side by side on two monitors? If so, Option 1 matters more to you.
2. **Rail contents.** Open projects only, or also pinned projects that stay when closed (Slack-style)?
3. **Shortcuts.** Are ⌥⌘1…9, ⌘\` and ⌃⌘P OK with your JetBrains keymap? Do you want the hold-⌘\` overlay?
4. **Badges.** Is "terminal running" useful for any process, or only for long-running ones such as a dev server? It could ignore jobs that last under about 3 s.
5. **Claude badge.** Should "Claude waiting for you" also bounce the Dock icon or send a notification when Kite is in the background?
6. **Default mode.** Collapsed 52 pt, or expanded with names? Should the rail auto-hide when only one project is open?
7. **Avatars.** Are initials and colour enough, or do you want a custom image or emoji per project?

## User decisions (2026-11-03)
- Architecture: Option 2 in two steps — step A: rail UI on today's one-window-per-project model; step B: single host window with in-place swap + "Open in New Window".
- Rail lists open projects only (no pinning); recents via clock button and ⌃⌘P.
- Default: collapsed (52pt), always visible (even with 1 project).
- Claude waiting while Kite in background: bell badge on tile only (no Dock bounce, no notification).

## Implementation deviations (step A, 2026-11-04)
- Kite Sky light `RailHover` #D8D8DE (spec #D1D1D8) and `ClaudeBadge` #B85A39 (spec #C15F3C): changed to pass the
  contrast guard against this repo's `SecondaryLabel` / `RunningIndicator`.
- High Contrast avatar variants (same hue and saturation, lightness only; one value for light and dark; white
  initials ≥ 7:1). Every other theme keeps the §1 fills.

  | Fill | Spec (other themes) | High Contrast | White initials |
  |---|---|---|---|
  | Sky | #1872CC | #13599F | 7.10:1 |
  | Fern | #1F7A4B | #1A653E | 7.06:1 |
  | Paper | #A8521F | #8C451A | 7.04:1 |
  | Dusk | #B0386A | #9A315D | 7.07:1 |
  | Violet | #6B4FBB | #6144B1 | 7.07:1 |
  | Teal | #0F7280 | #0D616D | 7.12:1 |
  | Graphite | #5A5F6B | #535863 | 7.13:1 |
- Popover padding (fix round 3, 2026-11-04): one value, 12 pt, on all four sides (spec §1 says 12/14), as the
  Supervisor asked; the key caps share the "Click to switch" text baseline.
- Collapsed footer (fix round 3): step A has two buttons ("+" and Recent; no Expand). Hairline, 4 pt, then 32 × 32
  buttons 2 pt apart (pitch 34, measured on renders 01/02), 10 pt bottom padding. Hover / pressed plates like the tiles,
  radius 12 × 32 / 40 = 9.6 pt.
- Badge rings (fix round 3): drawn as holes in the avatar plus bumps of the plate (when a plate shows), not as discs
  painted in a matching colour. Same look as renders 01/02; the ring is always the real surface behind the tile.
