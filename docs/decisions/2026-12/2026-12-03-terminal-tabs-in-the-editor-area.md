# A terminal tab can move into the editor area's tab strip and back, keeping its session
- **Date:** 2026-12-03
- **Author:** Supervisor (PO ask 2026-12-03, ships in 0.1.8); recorded by the TERMTAB Lead

- **Context:** The PO asked for a terminal to live as a tab in the top (editor) strip, next to file and diff tabs
  (brief `TERMTAB`). Moving it must keep the same session: the process, scrollback, selection, title, agent badge
  and bell. Kite is terminal first (PO 11-24), so the bottom panel stays the default.
- **Decision:**
  - The session owns its `NSView` (`TerminalSurface.hostedView`); a move only changes which
    `TerminalHostContainerView` adopts it (`addSubview` reparents it). A container never removes a view it no
    longer parents, and takes its view back if it is shown again after another container held it.
  - Placement is `TerminalTab.isInEditorArea`, set only by `TerminalTabsViewModel+Placement`. `tabs` keeps every
    terminal (bell, agents, menu bar, restore, close and quit questions see them all); the panel shows `panelTabs`
    and its `selectedTabID` is always one of them.
  - The editor strip holds a terminal as an `EditorTab` with `terminal` set (the ADR 0039 diff-tab pattern: its
    editor never opens; `EditorTab.isFile` replaces the `diff == nil` checks). `WorkspaceViewModel+TerminalTabs`
    keeps both sides in step: move up/down, New Terminal in Editor Area, a closed terminal leaves the strip,
    `select(id:)` of an editor-area tab activates it there.
  - The main area stacks every editor-area terminal (`EditorAreaTerminalsView`, only the active one visible), each
    with its Chat (`ChatTabHost`), so a tab switch never re-hosts a view.
  - Entry points: the pill's "Move to Editor Area", the strip chip's "Move to Terminal Panel", File → "New Terminal
    in Editor Area" and File → "Move Terminal Tab to Editor Area / to Panel" on ⌃⌘T (`ShortcutAction
    .moveTerminalTab`, both presets). Drag between strips is not built.
  - Keyboard: ⌘W closes the focused terminal (either place); Show Next / Previous Tab work while a strip terminal
    is focused; ⌃⌘C acts on the strip terminal that had the keyboard last (`actingTabID`). After a move the moved
    tab claims the keyboard (`focusClaimTabID`) so the panel's next selection does not take it.
  - Close: the chip asks Terminate / Cancel as the panel does; Close Others and Close Tabs to the Right leave
    terminal tabs open (a bulk action never ends a running program).
  - Restore: `TerminalTabRecord.isInEditorArea` (written only when `true`), within record version 4: an older build
    ignores the key and restores the tab to the panel. Editor-area terminals are appended to the editor strip after
    the editor's own restore, in their order; the editor record never lists them.
  - The bell / "needs you" count a strip terminal as in view while it is the editor area's active tab.
- **Alternatives considered:**
  - A strip item enum (`file | diff | terminal`) in `EditorTabsViewModel`: cleaner types, but every extension and
    view of the strip changes; the `diff` precedent already covers a non-file tab.
  - A second `TerminalTabsViewModel` for the editor area: two owners of sessions, every agent/bell/restore path
    doubled, and a move would have to hand a live session over.
  - Recreating the view on a move: SwiftTerm's view holds the buffer; recreating would lose scrollback and
    selection.
  - ⌘1…9 for tabs: they are Go to Project 1…9 today; left as they are.
- **Consequences:** Features that act on "the selected terminal" (Command History insert, Run, New AI Session's
  folder, Send to Coordinator from the File menu) still mean the panel's selected tab; the focused-tab commands
  (prompts, scrollback, Copy Clean, images) follow the focus into the editor area. The image viewer stays a panel
  overlay. Watch: a move while a Chat is maximized, and focus after moving the last panel tab.
