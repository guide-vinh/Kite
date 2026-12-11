# Reopen Closed Tab: one in-memory list per project, ⌥⇧⌘T, files and terminals, no command run again
- **Date:** 2026-12-11
- **Author:** Supervisor (REOPENTAB brief, 2026-12-09, PO full authority 2026-11-24); recorded by Peer REOPENTAB2

- **Context:** The REOPENTAB brief (`docs/slp/handoff/work/reopentab/BRIEF.md`) asks for one command that brings back
  the last tab closed in a project window, editor or terminal, newest first, through the existing restore paths
  (`EditorTabsViewModel+Restore`, `TerminalTabsViewModel+Restore/+Scrollback`). ⇧⌘T, the usual key, is New AI Session.
- **Decision:**
  - One `ClosedTabHistory` per `WorkspaceViewModel`, in memory only, at most `Limits.maxClosedTabs` (20) entries, shared
    by file and terminal tabs so the last closed comes back first. Gone when the project closes or Kite quits.
  - Close Others / Close Tabs to the Right note each tab; a close the user cancelled notes nothing.
  - File tab (`EditorTabsViewModel+Reopen`): the same pane while it exists, the same slot, caret, scroll, soft wrap and
    Markdown preview (`EditorBuffer.requestViewState`); a file open again already is selected; a gone file shows
    `ReopenClosedTabError.fileMissing` in the banner and its entry is dropped; unsaved text that the user discarded
    does not come back. The reopened tab is a permanent tab, not a preview. Diff and image tabs are not kept.
  - Terminal tab (`TerminalTabsViewModel+Reopen`): a new shell in the tab's folder with its name, back in the panel or
    the editor area where it was; its old output above the prompt only while "Restore terminal output" is on, kept in
    memory and capped by `Limits.maxRestoredScrollbackLines` / `maxRestoredScrollbackBytes`. FR-TERM-25 stays: the
    closed tab's saved output file is deleted with it. It never runs a command again and never resumes an AI session,
    and no Resume offer is shown.
  - Shortcut ⌥⇧⌘T (`ShortcutAction.reopenClosedTab`, global context) in both presets: ⇧⌘T stays New AI Session and
    ⌥⌘T is the system Hide Toolbar. Conflict test `ReopenClosedTabShortcutTests`.
  - Where: File > Reopen Closed Tab right after Close Tab (`CloseCommands`), and `ReopenClosedTabMenuItem` in the
    context menus of the terminal panel's tabs, the editor's file tabs (end of the closing section) and the editor
    area's terminal tabs. All are disabled while the list is empty.
- **Alternatives considered:**
  - Persist the list across relaunch: rejected by the brief (in memory only); a relaunch already restores open tabs.
  - Keep the closed terminal's output file until the list drops it: rejected, it would change FR-TERM-25.
  - Resume the AI session of a reopened terminal: rejected, a command never runs by itself.
  - ⌥⌘T: taken by the system Hide Toolbar; ⇧⌘T: New AI Session.
- **Consequences:** Spec FR-KEY-15. Kept terminal output costs memory up to the restore limits per entry, at most 20
  entries per project. Live rows `reopentab/*` cover the menu, the key, the context menus, Split and Tabs, split panes,
  a second window, dark and VI.
