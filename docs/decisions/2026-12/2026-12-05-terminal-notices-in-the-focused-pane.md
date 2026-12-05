# In Tabs layout the terminal's notices show in the focused editor pane, over any tab
- **Date:** 2026-12-05
- **Author:** tabsfix Peer (Supervisor brief, CROSSMODE fixes); recorded by the tabsfix Peer

- **Context:** CROSSMODE F7 (`docs/slp/reports/2026-12-05-crossmode.md`). In Tabs layout (ADR 2026-12-04
  terminal-layout-mode) the panel is hidden, and its notices (`TerminalNoticesView`: the fallback environment
  notice, New AI Session's notice, the coordinator's hint) were drawn only above the editor area's terminal of a pane
  whose active tab is a terminal (`EditorAreaTerminalsView`). New AI Session with an invalid command opens no tab, so
  with a file tab active its notice was never seen. In Split layout the panel shows the same notices over any file.
- **Decision:** while the terminals are editor tabs, `EditorPanesView` draws `TerminalNoticesView` once, in the
  focused pane's column under the error banner, whatever tab the pane shows (a file, a diff, a terminal, none).
  `EditorAreaTerminalsView` no longer draws notices.
- **Alternatives considered:**
  - Show only New AI Session's notice over a file tab and keep the others over terminals: two placements for one
    group of notices, and the fallback notice would still hide while a file is shown, unlike Split layout.
  - On an invalid command, activate a terminal tab so its notice shows: does nothing when no terminal tab is open,
    and moves the user away from the file for a notice.
  - Keep one copy per pane showing a terminal (the old placement): two copies of a notice while both panes show
    terminals.
- **Consequences:** a notice now sits over a file tab in Tabs layout until dismissed, as it does in Split layout
  above the panel. The error banner and the notices share the focused pane's column, banner first.
