# 0028 — Adjustable font size: code font zoom, separate editor size, sidebar text size
- **Status:** Accepted (pending Supervisor review of step 22)
- **Date:** 2026-10-30

## Context
- The user added adjustable font size to the scope (`../DECISIONS.md`, 2026-10-30 "Scope added by the user:
  adjustable font size"): View > Bigger / Smaller / Actual Size for the code font, separate editor and terminal size
  settings, and a sidebar text size. Brief `../slp/briefs/22-font-size.md`.
- Before this step the editor used the terminal font settings (`terminal.fontName` / `terminal.fontSize`) read from the
  store when a view rendered (not live); the terminal font was already live through `TerminalAppearanceSync`.

## Decision
- **Zoom logic is a pure type.** `CodeFontZoom` (App/Models) works on `CodeFontSizes` (editor, terminal): step
  `Limits.codeFontZoomStep` = 1 pt (Xcode and Terminal.app zoom by whole points), limits `Limits.minCodeFontSize` /
  `maxCodeFontSize` (8 / 36, renamed from the terminal-only names; one source). Both sizes move by
  `min(step, room of the nearer one to the limit)`, so their difference is always kept; an item is disabled when that
  amount is 0. Actual Size returns each size to its own default.
- **Editor size key with migration.** `editor.fontSize` is `Double?`, default `nil`; while `nil` the editor size is the
  stored terminal size, so existing users see no change. The first edit stores a value.
- **One shared, observable source.** `AppearanceSettingsViewModel` owns both sizes and the sidebar size (clamped,
  persisted). `EditorViewModel.configuration` reads the editor size and family from it (injected through
  `EditorTabsViewModel` from the workspace's `TerminalTabsViewModel.appearance`, the one shared instance), so SwiftUI
  re-renders every editor of every window on a change.
- **Menu.** `ViewCommands` adds the three items before SwiftUI's View-menu toolbar group. SwiftUI allows one key
  equivalent per item, so ⌘= is a hidden AppKit `NSMenuItem` with `allowsKeyEquivalentWhenHidden`
  (`CodeFontBiggerAlias`) inserted right after Bigger by the app delegate; `applicationDidUpdate` re-inserts it if
  SwiftUI rebuilt the menu (a constant-time check while it is in place). SwiftUI also rebuilds the View menu inside
  the key-equivalent search itself (`menuNeedsUpdate`) and drops the alias, which is too early for any after-event
  reinstall (step 25 fix round A1-2: 5–6 of 8 ⌘= presses reached it). So the app delegate also observes
  `NSMenu.didAddItemNotification` synchronously: when SwiftUI inserts Bigger into a main-menu menu without the alias,
  the alias is appended to that menu at once, before AppKit compares its keys. Proven by hosted tests that send ⌘=
  key events through `NSApp.mainMenu.performKeyEquivalent` and, 8 in a row, through `NSApp.sendEvent`. Since step 25
  round B the mechanism is the base class `HiddenMenuAlias` (ADR 0033), shared with the Changes tool window's ⌘9.
- **Terminal pty size.** SwiftTerm's font setter already re-measures and calls `resize(cols:rows:)` →
  `sizeChanged` → `LocalProcessTerminalView` sets `TIOCSWINSZ`; kept as is and proven with `TIOCGWINSZ` on a real pty.
- **Editor top line.** `EditorController` records the line at the top of the viewport (and the offset into it) before
  any configuration change on the same buffer and scrolls back to it afterwards (offset scaled by the size ratio):
  AppKit's own anchoring loses the position on long documents (non-contiguous layout).
- **Sidebar typography tokens.** `SidebarTypography` (App/Constants) holds fonts and row heights per
  `SidebarTextSize`; `AppThemeModifier` puts the chosen set in the environment (`\.sidebarTypography`). Medium is the
  original look exactly; Small / Large use 11 / 15 pt names (macOS's sidebar sizes) and rows scaled by 11/13 and 15/13.

## Alternatives considered
- **Zoom only the focused pane** (editor or terminal): rejected, the user asked for both together.
- **Half-point zoom step** (the Settings stepper's): about 20 presses across the range.
- **Local `NSEvent` monitor for ⌘=**: works without the menu but bypasses menu enablement and is invisible to the
  menu-level checks; the hidden menu item keeps ⌘= in the menu system like every other shortcut.
- **Store the editor size with a non-optional default**: would change the editor size for users who had set a
  terminal size.
- **Scaling the whole UI (Dynamic Type-like)**: out of scope; only the listed lists and tab labels scale.

## Consequences
- The editor's font family still comes from the terminal setting; only the size is separate.
- Every configuration change (also tab width, wrap or theme) now keeps the top line; it lays out the text down to that
  line first (as restoring a scroll position already did).
- At Large, long file names and terminal titles truncate sooner (tail / middle truncation with tooltips, as before);
  localized labels are checked not to clip at the smallest window.
