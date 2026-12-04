# A project's terminals live in the panel (Split) or as editor tabs (Tabs), switched as one
- **Date:** 2026-12-04
- **Author:** PO (revised spec relayed by the Supervisor, live0110 follow-up); recorded by the live0110 fix Peer

- **Context:** The 0.1.10 pre-release live check (docs/slp/handoff/work/live0110/REPORT.md, TT.move.png) showed that
  moving the only terminal to the editor area (⌃⌘T, ADR 2026-12-03 terminal-tabs-in-the-editor-area) left an empty
  "No terminal" panel, as if the session were gone. The PO asked that moving a terminal to tabs move all of them, with
  a button to go back to the two-part layout, worked out end to end. Moving one tab at a time is replaced.
- **Decision:** `TerminalLayoutMode` (`split`, the default; `tabs`) per project, held by `TerminalTabsViewModel`
  (`layoutMode`, `+LayoutMode`) and remembered in `AppSettings.terminalTabsLayoutProjects` (independent of Restore
  terminal tabs, so closing the last terminal keeps the mode). `WorkspaceViewModel+TerminalLayout` switches it:
  `showTerminalsAsTabs()` moves every panel terminal to the end of the editor strip in panel order, the selected one
  active with the keyboard; `showTerminalsInPanel()` moves every editor-area terminal back in strip order, shows the
  panel and selects/focuses the editor's active terminal. In `tabs` the bottom panel is hidden (`WorkspaceSplitView`
  `hidesBottom`, whatever the Terminal tool window's stored state), every new terminal (⌘T, "+", New AI Session, the
  Coordinator, Run tasks, Resume/AUTORESUME's restored tabs, the restore) opens in the editor strip (`openTab`,
  `rememberedTabs`), the Terminal tool window key focuses the terminal tab, and the panel's notices (fallback
  environment, New AI Session, the Coordinator hint) are drawn over the editor area's terminal (`TerminalNoticesView`).
  ⌃⌘T (`ShortcutAction.moveTerminalTab`, unchanged key), File > "Show Terminals as Tabs" / "Show Terminals in Panel",
  the pill's and the editor terminal tab's context menus all toggle the mode. Buttons (`TerminalLayoutButton`, the
  panel's 24 × 24 icon style, tooltip with the key from the keymap): `rectangle.topthird.inset.filled` in the panel
  header (Split) and `rectangle.bottomthird.inset.filled` in the editor strip's trailing toolbar (Tabs), next to the
  editor-area Maximize (`ToolWindowsViewModel+EditorMaximize`, same snapshot and restore as Maximize Terminal).
- **Alternatives considered:** Keep per-tab moves and only change the empty panel's text ("Terminal in the editor
  area", the first plan for live0110 item 1): rejected by the PO, the panel would still take room for nothing. Switch
  to Tabs on its own when a drag empties the panel: rejected, the panel is then gone and a terminal cannot be dragged
  back (DRAGTABS DT.move drags it back onto the panel's header); a drag stays a one-tab move and may leave a mixed state.
  Keep the mode in the tabs record (`TerminalTabsRecord`): rejected, that record is dropped when no tab is open or when
  Restore terminal tabs is off.
- **Consequences:** The per-tab "Move to Editor Area" / "Move to Terminal Panel" strings are gone; the live-check
  harness looks for "Show Terminals in Panel" on editor terminal tabs (`TermTabLabels`), and TT.move / TT.restore drive
  the new buttons. File > New Terminal in Editor Area and DRAGTABS drags still move one terminal in Split mode (a mixed
  state); the next switch moves all. In Split mode a drag of the last pill still leaves the empty "No terminal" panel
  (by design, it is the drop target back). Editor-area Maximize is not remembered across launches (Maximize Terminal
  is).
