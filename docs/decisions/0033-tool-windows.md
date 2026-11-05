# 0033 — Tool windows: Files, Changes, Search and Terminal, shown, hidden and focused by their keys
- **Status:** Accepted (pending Supervisor review of step 25 round B)
- **Date:** 2026-11-04
- **Revised:** 2026-11-05, step 25 round C2: Search is no tool window any more (see "Revision: Search becomes a popup").

## Context
- Phase 2 asks for IntelliJ-style tool windows (`../DECISIONS.md`, 2026-11-02 "Resume: Phase 2 scope chosen by the
  user"; brief `../slp/briefs/25-keymap-search-everywhere.md`, round B). The keymap presets (ADR 0030, numbered 0029 on
  the step-25 branch before main was merged) already bind ⌘1 / ⌘0 (+ ⌘9) / ⌘3 / ⌥F12 (JetBrains) and ⌘1 / ⌘2 / ⌘3 / ⌃` (Kite classic).
- Before this round the sidebar (a `NavigationSplitView` column with three segments) and the bottom terminal panel
  (an `NSSplitView` pane) were always shown; only their sizes were stored.

## Decision
- **One view model per project window.** `ToolWindowsViewModel` holds whether the sidebar column is shown, which
  segment it shows, and whether the terminal is shown; `ToolWindow` (`files`, `changes`, `search`, `terminal`) names
  them. The three sidebar tool windows are segments of one column (one shown at a time, one shared width); showing
  one selects its segment.
- **The key toggles IntelliJ's way.** Hidden → show and focus; shown, not focused → focus; focused → hide and focus
  the editor. Focus is requested through per-tool-window counters that the views take once (`takeFocusRequest`), so
  a view that appears again does not steal focus for an old request; the views report focus back (FocusState for the
  tree, the Changes list and the Search field; the terminal's existing first-responder tracking).
- **Esc.** Files, Changes and Search return focus to the editor on Esc (`onKeyPress`), unless the key window's first
  responder has marked text (an input method composing: Esc is its own). With no editor tab Esc does nothing (the key
  is left unused). The terminal keeps Esc for the shell (vim, Claude Code) and is left with its tool window key.
- **Hiding.** The sidebar column collapses (`NavigationSplitViewVisibility.detailOnly`, no animation; its content is
  replaced by an empty view so no list keeps focus) and the editor tab strip gets the traffic lights' width as a
  window-drag inset. The bottom pane is a hidden arranged subview of the `NSSplitView` (no space, no divider); focus
  inside it goes back to the window; a terminal tab never takes focus while its panel is hidden. Sizes are never
  reported while hidden and are restored when shown.
- **Persistence.** `toolWindows.sidebarVisible`, `toolWindows.sidebarTab`, `toolWindows.terminalVisible`
  (`AppSettings`), app-wide like the pane sizes: written at every change, read when a window opens.
- **Menu.** View → Tool Windows (`ToolWindowCommands`): four SwiftUI `Toggle`s (check mark while shown) with the
  preset's keys, acting on the key window's workspace (`\.workspace`), disabled otherwise. ⌥F12 and ⌃` are plain
  SwiftUI key equivalents (verified on the real `NSMenuItem`).
- **⌘9 alias, one mechanism.** The hidden-item technique of View > Bigger's ⌘= (ADR 0028, fix round A1-2) is now a
  base class, `HiddenMenuAlias` (placement after the primary item by its current key, key from the keymap, synchronous
  re-add when SwiftUI inserts the primary item, reinstall on every app update). `CodeFontBiggerAlias` and
  `ChangesToolWindowAlias` are subclasses; the app delegate keeps a list of aliases. The ⌘9 alias runs the Changes
  item itself (`performActionForItem`), so it acts on the key project window exactly like it. In a menu that does not
  auto-enable its items (SwiftUI's submenus) the alias asks its target to validate it on every install, as
  auto-enabling would.
- **New terminal tab shows the terminal.** A tab the user opens (⌘T, Open Terminal Here) shows and focuses a hidden
  terminal; the first tab the panel opens by itself does not.

## Revision: Search becomes a popup (step 25 round C2, 2026-11-05)
- The user asked for search in its own popup. Find in Files is now the Find in Files popup (ADR 0034); the sidebar has
  two segments, Files and Changes. `ToolWindow` is `files`, `changes`, `terminal`; `SidebarTab` is `files`, `changes`.
  A `toolWindows.sidebarTab` of "search" stored by an earlier version cannot be decoded and reads as the key's
  default, Files.
- The `showSearchToolWindow` action keeps its key (⌘3 in both presets, no preset table changed). Its View → Tool
  Windows entry stays in that submenu as a **plain item without a check mark** that opens the popup, like Edit → Find
  in Files… (⇧⌘F). [design choice] It stays there rather than moving under Find because that is where IntelliJ lists
  its ⌘3 Find tool window, so JetBrains users find the key where they look; and a second Find in Files item under Edit
  would show the same title twice.
- Esc in the popup does not focus the editor: it closes the popup and gives the keyboard back to the view that had it
  (which may be the terminal). Files and Changes keep the Esc rule above. The text "Files, Changes and Search" above
  reads "Files and Changes" since this revision.

## Alternatives considered
- **Hide the sidebar by removing the `NavigationSplitView`.** Rebuilds the main column (editor, terminal hosts) on
  every toggle. Rejected.
- **Collapse the bottom pane by moving the divider to the edge.** Leaves a divider and makes AppKit report sizes that
  look like user drags. Rejected for the hidden arranged subview.
- **A second visible Changes item for ⌘9.** Two "Changes" items in the menu. Rejected; the hidden alias keeps one.
- **Esc in the terminal returns to the editor.** Breaks vim and Claude Code. Rejected (IntelliJ's default too).

## Consequences
- Every new sidebar panel must be a `ToolWindow` case with a keymap action in both presets. A keymap action may open
  something that is not a tool window (⌘3 since round C2); its Tool Windows item then has no check mark.
- The `HiddenMenuAlias` observer runs for every item SwiftUI adds anywhere in the main menu, now for two aliases.
- Not verified live: real key presses, Esc during a real IME composition, macOS 14, VoiceOver of the hidden column.
