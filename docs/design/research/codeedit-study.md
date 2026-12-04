# CodeEdit design study for Kite (rounds 2 and 3, read-only research, 2026-11-02)

**Scope.** This is a read-only study of CodeEdit's UI source. It compares CodeEdit with Kite and gives a recommendation for each area. No Kite code was changed.

**Sources**
- `CE` = `scratchpad/ext/codeedit-src/CodeEdit/Features/`, a shallow clone at `fa2aebd` (2026-08-18).
- `WW` = `scratchpad/ext/welcomewindow-src-parent/ww/Sources/WelcomeWindow/`. This is CodeEdit's separate `WelcomeWindow` SwiftPM package (MIT). It is referenced in `CodeEdit.xcodeproj/project.pbxproj:1763`.
- README banner: `scratchpad/ext/codeedit-img/banner.png`. It is a 2022 marketing render, so it can differ from the current source.
- Everything was only read with grep, sed and head. Nothing was built, resolved or executed.

**Kite side**
- The main checkout `/Users/<user>/Documents/GitHub/Kite` returned `EPERM` (macOS privacy protection) for both Bash and Read, so I could not read it.
- Kite facts below come from the round-6 rsync copy `scratchpad/ui/round6/repo` (main at `b559da8`) and from the round-6 review draft (`scratchpad/ui/round6/doc-head.md` and `doc-mid.md`). These are the same contents as `design-ui-r6.md`.
- ⚠ If main has moved past `b559da8`, re-check the Kite numbers.

**Labels**
- **[src]** = read in source, with a file:line citation.
- **[inf]** = my inference or opinion.
- **[r6]** = taken from the round-6 review.
- Decisions are tagged **[adopt]** (take as is), **[adapt]** (take the idea, change the details) and **[skip]**.

---

## 1. CodeEdit's design language in short
- **[src] It is Xcode, re-implemented almost literally.**
  - Navigator / editor / inspector are `NSSplitViewItem`s (`sidebarWithViewController`, `inspectorWithViewController`), in `CE/Documents/Controllers/CodeEditSplitViewController.swift:87-116`.
  - Navigator tabs are an icon row. Editor tabs are 28 pt, under them is a 28 pt jump bar, and at the bottom is a 29 pt status bar that also switches the utility area.
  - Welcome is a 740×460 window with a fixed two-column layout. Settings copies System Settings: a searchable sidebar with colored rounded-square icons.
- **[src] Colours come from the system almost everywhere.**
  - `controlAccentColor`, `secondaryLabelColor`, `separatorColor`, `unemphasizedSelectedTextBackgroundColor`.
  - `NSVisualEffectView` materials: `.headerView` for the tab and jump bars (`CE/Editor/Views/EditorAreaView.swift:178-180`), `.contentBackground` and `.underPageBackground` for the terminal (`CE/UtilityArea/TerminalUtility/UtilityAreaTerminalView.swift:174-186`), and `.bar` for the status bar (`CE/StatusBar/Views/StatusBarView.swift:77`).
  - Only 13 hard-coded `Color(red:/hex:)` exist in the whole Features tree, mostly file-type tints.
  - The only custom colour assets are FolderBlue, CoolGray, Steel, Amber and Scarlet (`CodeEdit/Assets.xcassets/Custom Colors/`).
- **[src] Type is small and dense.**
  - 11 pt for tab titles, the jump bar and the status bar (status bar 11 medium).
  - 13 pt for navigator rows (at the 22 pt row height).
  - Icon glyphs are 13–14.5 pt regular. The accent marks selection, and `.fill` symbol variants mark "on".
- **[src] Theme files separate the editor palette from the terminal palette.** `DefaultThemes/Default (Light).cetheme:10-61` has an `editor{}` block (text, comments, strings, keywords with `"bold": true`, types…) and a `terminal{}` block (16 ANSI slots). This is exactly the decoupling round 6 asked for.
- **[inf] Character.** It is neutral and native, and the brand only shows in the app icon. It looks like Xcode (not like Nova), and that is the main thing to learn from it. It matches direction "A — Native Pro" almost one-to-one.
- **[src] Accessibility is thin.**
  - About 90 `accessibility*` modifiers in total.
  - No `accessibilityReduceMotion`, `reduceTransparency` or `differentiateWithoutColor` handling anywhere (grep found 0 hits).
  - Editor tabs announce only the file name, as `.isStaticText` (`CE/Editor/TabBar/Tabs/Tab/EditorTabView.swift:150-152`). There is no selected trait and no edited state. **Kite is already better here and must not regress.**

---

## 2. Area by area

### 2.1 Window structure (navigator / editor / inspector / utility)
**What CodeEdit does**
- [src] `CodeEditSplitViewController.swift:12-15`: sidebar minimum 242 pt, snap width 272 ± 10.
- Main content minimum 200 (`:88`). Navigator `titlebarSeparatorStyle = .none`, main `.line` (`:87,104`).
- Inspector minimum 242, maximum unbounded (`:113-116`).
- Toolbar: `.unifiedCompact` when collapsed, otherwise `.automatic` (`CodeEditWindowController+Toolbar.swift:17-27`). It has bordered `sidebar.leading` and `sidebar.trailing` toggle items (`:138-155`).

**Kite now**
- [src] Sidebar default 260, minimum 190 (`repo/App/Constants/Layout*.swift`).
- A custom 40 pt title row with tabs inside it (`titlebarRowHeight = 40`).
- No inspector. Get Info is a popover or detail view.

**Recommendation for Kite**
- **[adopt] the separator rule.** No hairline under the sidebar's title area, one hairline under the content's title area. This matches r6 "single hairline per edge".
- **[adapt] the sidebar minimum.** Raise it from 190 to about 220. [inf] 242 is sized for 9 navigator icons. Kite has 3, but 190 truncates the header once avatar and branch land there (round 2).
- **[skip] the inspector pane.** Kite is "lightweight". Get Info stays a popover.

### 2.2 Navigator tabs and icons (round 2: "navigator icons")
**What CodeEdit does**
- [src] Symbols: project `folder`, source control `vault`, search `magnifyingglass` (`CE/NavigatorArea/Models/NavigatorTab.swift:20-25`).
  - ⚠ `vault` is a **custom symbol from the CodeEditSymbols package**, not an SF Symbol. Don't copy it.
- Icon button (`CE/CodeEditUI/Views/WorkspacePanel/WorkspacePanelTabBar+IconButton.swift:20-35`):
  - Glyph `.system(size: 13)`.
  - `.symbolVariant(.fill)` when selected (before macOS 26).
  - `.help(title)` and `accessibilityLabel(title)`.
- Bar (`WorkspacePanelTabBar.swift:57-59`): idealHeight 28 (27 before Tahoe), horizontal padding 8. Tabs share the width equally.
- Colour comes from `IconButtonStyle.swift:71-75,85`: selected = `controlAccentColor`, others = `secondaryLabelColor`, whole bar at 0.5 opacity when the window is inactive.
- A tab bar position setting (top or side) exists, default top (`GeneralSettings.swift:73`).
- Search and filter field sit at the **bottom** of the navigator (`ProjectNavigatorToolbarBottom.swift`, `NavigatorFilterView.swift:76-105`, minimum height 28, field font 13).

**Kite now**
- [src] `SidebarTabPicker` is an `EqualSegmentedControl` with "Files | Changes | 🔍". The search segment is 34 pt wide, insets 6/12/8/12 (`repo/App/Views/SidebarTabPicker.swift`, `Layout+Chrome.swift:29-34`).
- [r6 #6] This reads as a web control.

**Recommendation for Kite**
- **[adopt] an icon row** of 3 equal-width icon buttons:
  - Height 28.
  - 13 pt glyph, regular weight; `.fill` variant plus accent colour when selected, `secondaryLabel` otherwise.
  - Window inactive → 0.5 opacity.
  - Each button gets `.help` and `accessibilityLabel`. Also keep `.isSelected` (CodeEdit omits it).
- SF Symbols for Kite:
  - Files: `folder`
  - Changes: `arrow.triangle.branch` (already `SymbolName.branch`) or `plusminus`
  - Search: `magnifyingglass`
- **[adapt] the Changes count.** [inf] Show it as a small badge on the Changes icon, since round 6 B wanted the count.
- **[skip] the side or top position setting and drag-to-reorder tabs.** Too much for 3 tabs.

### 2.3 File tree rows (metrics, icons, colours)
**What CodeEdit does**
- [src] Rows are `NSOutlineView`.
  - `rowHeight` is 22 by default (`ProjectNavigatorViewController.swift:53`).
  - A size setting gives Small/Medium/Large = 20/22/24 pt (`GeneralSettings.swift:279-295`). The font follows the row: 11/13/14 pt (`StandardTableViewCell.swift:195-202`).
  - Icon column 22 pt wide, symbol `pointSize = fontSize`, `.regular`, `.medium` scale (`:101,108`).
  - Secondary label (git status) is `fontSize-2`, bold, right-aligned (`:90,153`).
  - `.inset` outline style only on macOS 26 (`:121`).
- Icons are SF Symbol templates mapped per file type (`CE/CEWorkspace/Models/CEWorkspaceFileIcon.swift:96-170`), for example:
  - `swift`
  - `curlybraces` (css)
  - `terminal` (sh/zsh/Makefile)
  - `photo`
  - `tablecells` (plist)
  - `checkmark.seal` (entitlements)
  - `chevron.left.forwardslash.chevron.right` (html)
  - `doc.plaintext` (md/txt)
  - `gearshape.2` (xcconfig)
  - `lock.doc`
  - fallback `doc`
  - ⚠ `doc.json`, `doc.javascript`, `doc.python`, `doc.ruby` and `atom` render via `NSImage.symbol(named:)`, which is the **CodeEditSymbols custom set**, not SF Symbols. Kite must not copy them.
- Colour per type (`:174-208`):
  - swift/html/rs: `.orange`
  - java/images/ts: `.blue`
  - css: `.teal`
  - js/py/LICENSE: Amber
  - json/yml/strings: Scarlet
  - plist/xcconfig/sh: Steel
  - default: Steel
- A setting switches between colour icons and monochrome (`fileIconStyle`, `GeneralSettings.swift:70`); monochrome uses CoolGray (`FileSystemTableViewCell.swift:136-144`).
- Folders:
  - `folder.fill`, `folder` when empty, `folder.fill.badge.gearshape` for the root and `.codeedit` (`CEWorkspaceFile.swift:223-229`).
  - Tinted FolderBlue: light ≈ #20B2F8, dark ≈ #5DB2DB (asset JSON).
- Git status is a trailing letter (`?` is shown as `A`), and symlinks get a glyph (`FileSystemTableViewCell.swift:95-102`).
- While filtering, folders use `labelColor`, non-matching files `secondaryLabelColor`, and matches are bold (`:69-82`).

**Kite now**
- [src] `FileTreeRowView`: row height 24 at Medium, 16 pt icon, 16 pt indent per level, 12 pt disclosure, 6 pt icon–label gap, indent guides.
- Icons are NSWorkspace document icons via `FileIconStore`, with SF fallbacks `folder` and `doc` (`FileIconView.swift`).
- [r6 #7] This gives three mixed icon languages.

**Recommendation for Kite**
- **[adopt] SF Symbol template icons mapped per file type.**
  - It is Kite's own table, using only real SF Symbols: `swift`, `curlybraces`, `terminal`, `photo`, `tablecells`, `doc.plaintext`, `doc.richtext`, `chevron.left.forwardslash.chevron.right`, `gearshape.2`, `lock.doc`, `checkmark.seal`, `text.quote`, `film`, `speaker.wave.2`, fallback `doc`.
  - For JSON, YAML, JS and Python use `curlybraces.square` or `doc.text` (no custom symbols).
  - This is the r6 shared change #5.
- **[adapt] the colours.** Use a *small* role set from theme tokens rather than CodeEdit's ~12 hard-coded colours. For example:
  - `FileTintCode` (orange-ish)
  - `FileTintData` (scarlet-ish)
  - `FileTintScript` (amber)
  - `FileTintMedia` (blue)
  - `FileTintNeutral` (secondary)
  - Folders = an `AccentSoft`-family tint.
  - [inf] Every tint needs a ≥ 3:1 non-text check against SidebarTint and SelectionFill in all 6 themes. CodeEdit does no such check.
- **[adopt] a "monochrome icons" option.** Default to colour.
- **[adapt] row metrics.** Keep Kite's 24 pt Medium. [inf] Kite's Sidebar text size setting already scales rows. Consider Small = 20 / Large = 26 if it drifts from the native look. Keep the icon at 16.
- **[adopt] the trailing git status letter in the tree.** Bold, 2 pt smaller than the row font. Kite already has status letters in Changes, so reuse that component.
- **[skip] `folder.fill.badge.gearshape` for the root.** The root is shown in the header (2.9), not as a row.

### 2.4 Editor tab bar (round 2: "Xcode-like editor tabs")
**What CodeEdit does**
- [src] Bar height **28** (`CE/Editor/TabBar/Views/EditorTabBarView.swift:15`). Background `.headerView` material (`EditorAreaView.swift:178-180`). A `Divider()` under it (`:122`).
- Tab width depends on content, not a fixed cell:
  - HStack spacing 3, 16×16 icon, title **`.system(size: 11)`**, italic for a temporary (preview) tab (`EditorTabView.swift:131-146`).
  - Horizontal padding **20** (`:153`). Deleted files are struck through (`:147`).
  - Tabs overlap by 1 pt (`EditorTabs.swift:256`). Overflow edges get shadows 5 pt (dark) / 7 pt (light) (`:356`).
- Separators: 1 pt wide, inset 8 pt vertically, black/white at 12 % opacity (`EditorTabBarDivider.swift:15-23`). They are hidden on both sides of the active tab (`EditorTabView.swift:127-128,179-180`).
- Active tab background (`EditorTabBackground.swift:31-47`):
  - `.contentBackground` material, plus `controlAccentColor` hue-rotated −5°.
  - Opacity: light 0.20 (0.10 when window inactive), dark 0.26 (0.22 when inactive).
  - Desaturated (`saturation 0`) when the editor pane isn't focused.
  - Dark mode adds +0.09 white `plusLighter`.
- Active title colour: accent in light mode, `.primary` in dark (`EditorTabView.swift:183-190`). Inactive window: content opacity 0.6 (active tab) / 0.4 (others) (`:172-176`).
- Close button (`EditorTabCloseButton.swift`):
  - A 16×16 hit area, **on the leading edge** like Xcode, `xmark` 11.5 pt rounded.
  - The dirty state replaces it with `circlebadge.fill` 9.5 pt until hover (`:28-35`).
  - Hover background is accent or systemGray at 6–10 %, pressed 25 %; radius 2, a circle on Tahoe (`:48,81-108`).
  - Visible only on hover or when dirty, with a 0.08 s ease (`:76-77`).
- Leading accessories: back/forward history plus a `multiply` button, a divider 10 pt tall. Trailing: a `slider.horizontal.3` options button (`EditorTabBarLeadingAccessories.swift`, `…TrailingAccessories.swift`). Accessory icon font 14 regular in a 24 pt button (`EditorTabBarAccessory.swift:13,32`).

**Kite now**
- [src] `EditorTabButton`:
  - Fixed width 120–220 (shared with the terminal), 12 pt horizontal padding.
  - Title `typography.secondary` (12 pt), no file icon.
  - Trailing 14 pt control: 7 pt dirty dot ↔ `xmark` 9 pt semibold.
  - 2 pt accent underline that moves with `matchedGeometryEffect`, dividers 1 pt full height.
  - Good accessibility: label includes preview and dirty state, `.isSelected`, a named Close action.
  - Tabs live inside the 40 pt title row.

**Recommendation for Kite**
- **[adapt] tab width.** Size tabs by content (padding about 16–20) with a minimum of about 100 and a maximum of 220. [inf] Fixed 120 pt cells are what make Kite's strip look like a spreadsheet.
- **[adopt] a file-type icon in each tab.** 16 pt, same mapping as the tree. Colour it only on the active tab of the focused pane, secondary otherwise. This is exactly CodeEdit's rule (`EditorTabView.swift:134-139`).
- **[adopt] separators.** 1 pt, inset 8 pt vertically, about 12 % label opacity, hidden next to the active tab. Kite currently draws full-height dividers.
- **[adapt] the active state.** Round 6 A says "selected tab = editor surface", which is cleaner than CodeEdit's accent wash. Fill the selected tab with ContentBackground and drop the underline.
  - [inf] CodeEdit's 20 % accent wash plus accent-coloured title is noisy next to Kite's tinted themes, and the accent title fails contrast risk in Kite Sky.
  - Keep CodeEdit's **inactive window = 0.6/0.4 content opacity** and **unfocused pane = desaturated**. They are cheap and correct.
- **[adopt] the dirty glyph swap.** Dirty shows a dot, hover turns it into `xmark`. Kite already does this.
  - [adapt] Use `circle.fill` about 7–8 pt in `AccentColor` or Sun, not secondary grey (r6 A said "amber dot").
  - Move the close button to the **leading** edge? [inf] Xcode and CodeEdit do this, Safari and Zed don't. **Skip** for now. Kite users have muscle memory, so keep it trailing.
- **[adopt] close hit target 16×16** (Kite: 14) and a hover background at 6–10 % label/accent, radius 3.
- **[adopt] italic title for the preview tab.** Kite already uses `previewTabTitle`; verify it is italic.
- **[adopt] strikethrough for a file deleted on disk.** Kite has a `deletedOnDisk` state; reuse it.
- **[adapt] tab title size.** Use 12 pt rather than 11, since Kite's floor is 11 for secondary text (r6 #12, "12.5 tabs").
- **[skip] history arrows and the `multiply` accessory in the strip.** Not in Kite's scope.

### 2.5 Jump bar / breadcrumb (round 2: "breadcrumb")
**What CodeEdit does**
- [src] Height **28** (`CE/Editor/JumpBar/Views/EditorJumpBarView.swift:26`), shown under the tab bar with a −1 overlap and its own `Divider()` (`EditorAreaView.swift:126-140`). It can be toggled.
- Crumbs are borderless `NSPopUpButton`s with `systemFont(ofSize: small)` (≈11 pt) and no arrow (`EditorJumpBarComponent.swift:65-67`). Each pops up a menu of **siblings**.
- Separator `chevron.compact.right` 9 pt medium (`:122-123`). The last crumb shows `chevron.up` / `chevron.down` 6 pt bold (`:129-135`).
- Hover background 5 % label, radius 4 (`:94-97`).
- Long crumbs truncate with an 80 % → 100 % fade mask and expand on hover (`:71-90`).
- "No Selection" at 11 pt (`EditorJumpBarView.swift:63-70`). Inactive window: 0.8 opacity (`:128`).

**Kite now**
- [r6] None. Round 6 warns that a jump bar adds height ("header too thick").

**Recommendation for Kite**
- **[adapt]** Add a breadcrumb of **24 pt** (not 28) under the tab strip.
  - Separator `chevron.compact.right` 9 pt, crumbs 11.5 pt secondary, last crumb `label`.
  - Hover background 5 % at radius 4.
  - Clicking a crumb opens a sibling menu (`NSMenu`), with a fade-truncation mask.
  - Add a Settings toggle, default on.
  - Path only in round 2, symbols later (r6 "won't map" #3).
  - Total header growth is then 24 pt; measure it against the r4 height complaint.

### 2.6 Utility area / terminal tabs (round 2: "pill terminal tabs")
**What CodeEdit does**
- [src] It is **not a tab strip.**
  - The utility area's *modes* (Terminal `terminal`, Debug Console `ladybug`, Output `list.bullet.indent`; `UtilityAreaTab.swift`) are icon buttons in the **status bar**, accent colour when selected (`StatusBarView.swift:52-63`).
  - Terminal sessions are a **leading sidebar list** (200/240/400 pt, `UtilityAreaTabView.swift:89`). Each row is a `Label` with the `terminal` icon and a renameable `TextField`, plus a context menu (Rename…, Kill Terminal, `UtilityAreaTerminalTab.swift:36-63`).
- Pane toolbar (`PaneToolbar.swift:16-36`): maximum height 27 (36 on Tahoe), padding 5, plus/minus buttons, toggles `square.leadingthird.inset.filled` and `square.trailingthird.inset.filled`.
- Terminal: 10 pt horizontal padding (`UtilityAreaTerminalView.swift:127`).
  - Background is the theme terminal colour when `useThemeBackground` (default true, `ThemeSettings.swift:62`).
  - Otherwise `.underPageBackground` in dark mode, `.contentBackground` in light (`:174-186`).
  - Buttons: `trash` (reset) and `square.split.2x1` (split, disabled).
  - [inf] Here the terminal surface really differs from the editor, as r6 point 1 asks.

**Kite now**
- [src] `TerminalTabButton` and `TerminalTabBarView`:
  - 34 pt bar, the same component and metrics as the editor tabs (r6 #5).
  - The branch chip sits in the terminal strip.

**Recommendation for Kite**
- **[adapt]** Keep a horizontal strip, since Kite has only terminals with no debug or output modes, but make it a *different family*. This is the r6 recommendation, and the B pill tabs fit it:
  - Bar 30 pt, pills 22–24 pt tall, radius 6.
  - Selected pill = AccentSoft fill with label text; others transparent with secondary text.
  - Leading `terminal` glyph 11 pt, a running dot, and the close button on hover.
- **[adopt] rename by double-click** plus a context menu (Rename…, Close, Close Others). CodeEdit only offers rename and kill.
- **[adopt] the terminal surface.** Make it one step off the editor (r6 A "#FAFAFB / #1A1A1E"), with 10 pt inner horizontal padding. Kite currently has 16 pt with no rhythm (r6 #9). Use theme colour rather than a material, because SwiftTerm contrast is measured against a fixed colour. (History: SwiftTerm was removed on 2026-12-04, TE-MIG-05.)
- **[skip] the session sidebar list.** [inf] Overkill for 1–4 terminals, and it costs 200 pt of width.
- **[adopt] split and hide icons on the trailing edge.** Use `square.split.2x1` and `chevron.down` / `square.bottomthird.inset.filled`, 14 pt in a 24 pt hit target, `.help` text on each.

### 2.7 Status bar
**What CodeEdit does**
- [src] Height **29** (37 on Tahoe) (`StatusBarView.swift:26-32`), background `.bar`, a top `Divider()` (black overlay in dark), HStack spacing 10, padding 10 (`:52-80`).
- Content, left to right:
  - Utility mode icons.
  - Spacer.
  - File info (encoding, line endings, indent pickers).
  - Cursor position.
  - Divider.
  - `square.bottomthird.inset.filled` to toggle the utility area.
- Font 11 medium (`StatusBarViewModel.swift:22`). Icon sizes 11 / 14.5 (`StatusBarIcon.swift:16-17`).
- Dragging the status bar resizes the utility area (`.cursor(.resizeUpDown)`, `:74`).

**Kite now**
- [src] No status bar. [r6] Direction C proposed one (24 pt). A and B put git state in the sidebar header.

**Recommendation for Kite**
- **[skip] for round 2.** It adds height again, and A/B already move git state to the header.
- **[adapt] for round 3, if wanted.** A 22–24 pt status bar with `Ln, Col`, language, indent, encoding and EOL as menu buttons (11 pt, secondary), plus a toggle for the terminal panel. CodeEdit's "drag the bar to resize the panel" is nice, but Kite has a split divider already, so skip that part.

### 2.8 Toolbar / title area (round 2: "sidebar project header with avatar + branch")
**What CodeEdit does**
- [src] The toolbar branch picker (`CE/CodeEditUI/Views/ToolbarBranchPicker.swift:34-66`) is two lines:
  - Project name in `.headline` (13 semibold) at 16 pt line height.
  - Branch in `.subheadline` (11) gray at 11 pt line height.
  - A 17×17 leading glyph at 14 pt: the custom `branch` symbol, or `folder.fill.badge.gearshape` when not a repo.
  - A popover of 340 pt width lists branches with `checkmark.circle.fill` on the current one.
  - Everything greys out when the window is inactive.
- Activity viewer: a 22 pt capsule-ish pill, radius 5, 10 % fill, minimum width 200 (`ActivityViewer.swift:46-60`).

**Kite now**
- [src] `SidebarHeaderView`: project name in `Typography.headline` plus the view-options menu in the 40 pt row. The branch is in the terminal strip.

**Recommendation for Kite**
- **[adopt] the two-line name/branch stack**, placed in the sidebar header (r6 B):
  - 24–28 pt project avatar.
  - Name 13 semibold.
  - Branch line 11 secondary: `arrow.triangle.branch main · ↑2 ↓1`, using SF `arrow.triangle.branch` instead of the custom symbol.
  - Clicking the branch line opens a branch popover (about 320 pt) with a checkmark on the current branch, if branch switching is in scope. Otherwise make it read-only with `.help`.
  - Grey out when the window is inactive.
  - Fit both lines in the 40 pt row: 16 + 11 + about 2 pt gap is 29 pt, which fits.
- **[skip] the activity viewer.** No tasks in Kite.

### 2.9 Welcome window (round 2/3: "Welcome window")
**What CodeEdit does**
- [src] Window (`WW/Views/WelcomeWindow.swift:61,73-74`): fixed **740×460**, `.hiddenTitleBar`, `.contentSize` resizability, clear window background.
- Left column, 460 wide (`WW/Views/WelcomeView.swift:68-146`):
  - 32 pt top space.
  - 128 pt app icon. In dark mode a 104 pt rounded (24) rectangle in the icon's dominant colour, blurred 64 at 0.5, sits behind it as a glow.
  - Title **36 bold**, subtitle "Version x (build)" 13.5 secondary, then 40 pt space.
  - Action buttons in a VStack with spacing 8.
  - Padding top 20, horizontal 56, bottom 16.
  - Background `.regularMaterial` plus 100 % white (light), or `.ultraThickMaterial` plus 27.5 % black (dark).
  - A close `xmark.circle.fill` with tertiary→secondary hover, padding 10.
- Action button (`WW/Views/WelcomeButton.swift:25-62`):
  - Height 36, padding 7, HStack spacing 7.
  - Icon 17 medium secondary in a 24 pt frame, title 13 semibold.
  - Background label colour at 5 % (10 % pressed), radius 8 (a capsule on Tahoe).
  - Three actions: New File, Clone, Open File or Folder…
- Right column, the recents list (`WW/Views/WelcomeWindowView.swift:76-108`):
  - `.listStyle(.sidebar)`, background `.regularMaterial` plus white 0.6 (light) or `.thickMaterial` plus black 0.075 (dark).
  - Rows 36 tall, 32 pt icon, name 13 semibold, path 11 secondary, spacing 8 (`RecentsListItem.swift:25-42`).
  - Empty state "No Recent Projects" in body secondary.
  - Supports drag-and-drop of a folder onto the window (`CodeEditApp.swift:39-43`).

**Kite now**
- [src] `WelcomeView`: brand column = 50 % of the width (`welcomeBrandColumnFraction`), 128 pt icon with a glow ellipse 420×380 at 0.16/0.19, plus a recents column.
- [r6 #11] "Two half-screens that don't talk"; "Open Folder…" is a grey capsule.

**Recommendation for Kite**
- **[adopt] the fixed compact window.** About 720–740 × 460, non-resizable, hidden title bar.
  - [inf] This alone fixes "small list in a big column".
- **[adopt] the 62/38 split.** Brand column 460, recents about 280, the recents column as a sidebar-material list.
- **[adopt] the action-button recipe.**
  - Height 36, radius 8, 5 % label fill, 17 pt icon + 13 semibold title.
  - Make the **primary** action (Open Folder…) the `PrimaryButtonFill` token so it reads as prominent. This fixes the spec gap.
- **[adopt] the recents row.** 36 pt, 32 pt folder icon, name 13 semibold, path 11 secondary (middle-truncated).
- **[adopt] drag-and-drop a folder onto Welcome.**
- **[adapt] title and glow.** Use a 30–32 pt bold title (36 is large for Kite's tone [inf]). Keep Kite's own glow, but tie it to theme `HeroTop` / `HeroBottom`, not the icon's dominant colour.
- ⚠ Licence: do not copy `NSImage+dominantColor.swift` or the package. Rebuild the layout from these metrics.

### 2.10 Settings window (round 2/3: "Settings window")
**What CodeEdit does**
- [src] Window (`CE/Settings/SettingsWindow.swift:16,23-24`): fixed width **715**, `.unified` toolbar, transparent title bar, `.contentSize`.
- Layout (`SettingsView.swift:153-209`): `NavigationSplitView` with sidebar column **215** and `.searchable(placement: .sidebar)`, detail **500**.
- 12 pages, each with a System-Settings-style **FeatureIcon** (`CE/CodeEditUI/Views/FeatureIcon.swift:55-81`):
  - 20 pt rounded square, radius size/4 continuous.
  - Colour fill: gray `gear`, blue `at`, green `arrow.triangle.turn.up.right.diamond.fill`, pink `paintbrush.fill`, blue `pencil.line`, blue `terminal.fill`, purple #6A69DC `cube.box.fill`, pink `bolt`… (`SettingsView.swift:28-99`).
  - White glyph inset size/8, a shadow at 25 % with radius size/40.
- Body: `Form` with `.formStyle(.grouped)` (`SettingsForm.swift:52`). A `.menu` material header appears on scroll (`:55-75`).

**Kite now**
- [src] `SettingsView`: `TabView` with three `.tabItem`s (General `gearshape`, Appearance `paintpalette`, Terminal `terminal`).
- [r6 #4] The selected tab label may be invisible. The body mixes styles.

**Recommendation for Kite**
- **[adopt] `Form` with `.formStyle(.grouped)`** for every pane body (r6 shared change #8). It is native, and it fixes the loose rows and the warm #FFFDF9 body.
- **[adapt] the window chrome.**
  - With **3 panes**, keep a toolbar-tab Settings window (native for ≤ 5 panes [inf]).
  - Switch to the sidebar + search layout (215 + 500, FeatureIcon 20 pt) only when Kite has more than about 5 panes.
  - If Kite moves to the sidebar layout later, build its own 20 pt rounded-square icon view: radius 5, white SF glyph, theme-independent system colours. That is a pattern, not CodeEdit code.
- **[adopt] fixed width plus `.contentSize`** so panes don't jump. Pick one width, for example 640.

### 2.11 Spacing, typography, materials and colours (cross-cutting)
**What CodeEdit uses**
- [src] Recurring metrics:
  - Bars 28/27/29.
  - Icon buttons 24×24 with 14.5 regular glyphs (`IconButtonStyle.swift:63,94-104`).
  - Bar text 11.
  - Paddings 4/5/7/8/10.
  - Radii 2 (close), 4 (crumb hover), 5 (pills), 8 (welcome buttons), size/4 (feature icons).
  - Hover backgrounds are label colour at 5 % (pressed 10–25 %).
  - Inactive window: 0.5 (icons) to 0.8 (jump bar) opacity.
- Colours: system semantic colours plus materials, with a theme only for the editor and terminal (and `useThemeBackground`).

**Kite now**
- [src] Spacing scale 2/4/6/8/12/16/24, row inner 6, hairline 1, icon 16.
- [r6 #12] One 13 pt tier and mixed radii.

**Recommendation for Kite**
- **[adopt] the "inactive window dims chrome" rule** via `controlActiveState`: icons 0.5, text 0.6–0.8. Kite has nothing like it today [inf from code read; verify].
- **[adopt] one shared icon-button style.** 24×24 hit target, 14 pt regular glyph, secondary / accent+`.fill` when on, hover 5 % label fill at radius 5.
- **[adopt] the hover/pressed opacity ladder** (5 % / 10 %), so every hover in Kite looks the same.
- **[adapt] system materials.** Use `.headerView` for the tab strip and `.sidebar` for the sidebar *only under* Kite's measured tint layer. r6 warns that vibrancy breaks measured contrast, so flatten to theme colours in High Contrast. CodeEdit's all-system approach doesn't fit Kite's 6-theme pipeline.
- **[adopt] the type ladder 11 / 12 / 13 / 13-semibold**, and keep Kite's r6 tiers. Don't adopt CodeEdit's 11 pt tab titles.

### 2.12 Editor theming (supports r6 shared change #1)
**What CodeEdit does**
- [src] Each `.cetheme` has separate `editor` and `terminal` sections. Keywords are `#AD3DA4` **bold** in Default Light (`DefaultThemes/Default (Light).cetheme:41-44`). Line highlight is #ECF5FF on a #FFFFFF background (`:11-21`).

**Recommendation for Kite**
- **[adopt] the separate palettes and bold keywords.**
  - Use Kite's own `Syntax*` tokens per theme, ≥ 4.5:1.
  - Kite takes the *structure* only. The theme files' colour values are an Xcode homage, so don't copy hex sets.

### 2.13 Accessibility
**What CodeEdit does**
- [src] It has labels and identifiers on panes: "Tab Bar", "Utility Area", "Project Navigator" (`EditorTabBarView.swift:22-24`, `UtilityAreaView.swift:23-25`, `ProjectNavigatorViewController.swift:134-135`).
- Gaps:
  - Tabs have no selected or edited state.
  - No reduce-motion handling (the close fade is 0.08 s).
  - No reduce-transparency fallback even though materials are everywhere.
  - Colour-only selection on navigator icons (accent + fill variant, so there is a shape cue too).

**Recommendation for Kite**
- **[adopt] the pane-level `accessibilityLabel` containers** (sidebar, tab bar, terminal area) if they're missing.
- **[skip]** everything else. Kite's existing rules are stricter: `.isSelected`, a dirty state in the label, named actions, `reduceMotion`, measured contrast.
- Add one new rule: **when Kite adopts materials, honour `accessibilityReduceTransparency` by falling back to the flat theme colour.** CodeEdit doesn't do this.

---

## 3. Prioritised top 10 for Kite (round 2 → 3)
Ordered by visual payoff per cost [inf]. "R2:" maps to the round-2 plan.

1. **Navigator icon row** replaces the segmented pill.
   - 28 pt, 3 equal 13 pt SF glyphs (`folder`, `arrow.triangle.branch`, `magnifyingglass`).
   - `.fill` plus accent when selected, `.help`, `.isSelected`.
   - R2: navigator icons. (§2.2)
2. **Sidebar project header.**
   - Avatar plus two lines: name 13 semibold, `arrow.triangle.branch main ↑2↓1` 11 secondary, fitting in the 40 pt row.
   - The branch leaves the terminal strip.
   - R2: sidebar header. (§2.8)
3. **One SF Symbol file-icon language.** A per-type table (real SF Symbols only), small themed tint roles, a monochrome option, and NSWorkspace icons dropped from tree and tabs. R2: icon consistency. (§2.3)
4. **Editor tabs, Xcode-like.**
   - Content-sized width (about 100–220, padding about 18), 16 pt type icon.
   - Inset 8 pt hairline separators hidden next to the active tab; selected tab = ContentBackground with no underline.
   - Inactive window 0.6/0.4 and unfocused pane desaturated.
   - 16×16 close target; dirty dot in accent or sun; italic preview; strikethrough when deleted.
   - R2: editor tabs. (§2.4)
5. **Terminal tabs as a different family.** 30 pt bar, 22–24 pt AccentSoft pills, `terminal` glyph, double-click rename, terminal surface one step off the editor with 10 pt padding. R2: pill terminal tabs. (§2.6)
6. **Breadcrumb**, 24 pt.
   - `chevron.compact.right` 9 pt, 11.5 pt crumbs, sibling menus, fade truncation, 5 %/r4 hover.
   - Settings toggle; path only.
   - R2: breadcrumb. (§2.5)
7. **Shared chrome primitives.**
   - A 24×24 icon-button style (14 pt glyph), hover 5 % / pressed 10 %.
   - Inactive-window dimming via `controlActiveState`.
   - Radii 3/4/5/8 concentric.
   - R2: icon consistency and micro-details. (§2.11)
8. **Welcome window rebuilt on CodeEdit's proportions.**
   - 740×460 fixed, 460 brand + 280 sidebar-material recents.
   - 36 pt action buttons (primary = PrimaryButtonFill).
   - 36 pt recents rows with 32 pt icons, drag-and-drop a folder.
   - R2/R3: Welcome. (§2.9)
9. **Settings on `Form(.grouped)`.** Fixed width, `.contentSize`, keep 3 toolbar tabs for now, and verify the invisible selected label first (r6 #4). R2/R3: Settings. (§2.10)
10. **(R3) Optional 22–24 pt status bar.** Ln/Col, language, indent, encoding and EOL menus at 11 pt, plus a terminal toggle. Also bold keywords in the new `Syntax*` tokens. (§2.7, §2.12)

---

## 4. Licence note
- CodeEdit and its `WelcomeWindow` package are **MIT** (`LICENSE.md`, "Copyright (c) 2022 CodeEdit").
- MIT would legally allow reuse with attribution, but **this study recommends ideas and metrics only.** Kite should take no copied Swift code, no assets (app icon, colour sets, images), no `.cetheme` colour sets and no custom symbols.
- Every symbol recommended above is a stock **SF Symbol**, and Apple's SF Symbols licence applies as usual.
- Items that **would need copying, so don't copy them:**
  - (a) CodeEditSymbols custom glyphs: `vault`, `branch`, `doc.json`, `doc.javascript`, `doc.python`, `doc.ruby`, `atom`. Use the SF replacements listed in §2.2, §2.3 and §2.8, or draw Kite's own.
  - (b) The `Custom Colors` assets (FolderBlue, Amber, Scarlet, Steel, CoolGray). Kite defines its own theme tokens.
  - (c) `NSImage+dominantColor` and the `WelcomeWindow` package. Re-implement the layout from the metrics.
  - (d) `.cetheme` palette values.
- Numeric metrics (28 pt, 11 pt, 0.12 opacity…) are not copyrightable expression. Using them is fine. [inf, not legal advice]
