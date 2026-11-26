# Maximize Terminal keeps the project rail (MAX-rail, PO option A; Peer design choices)
- **Date:** 2026-11-19
- **Author:** MAX-rail, PO option A; Peer design choices

- **Maximized, the window keeps its rail column, drawn collapsed (icons) whatever the rail's width was.** The
  override is per window (`\.projectRailForcesCollapsed`, set by `ProjectRailSidebar` while the terminal is
  maximized); the app-wide `projectRailIsExpanded` setting is never written, so restoring brings the rail back as it
  was and other windows keep theirs. The footer's Expand / Collapse Rail button is left out while forced collapsed
  (it would do nothing visible in this window). The terminal panel is placed as the main panel is with the sidebar
  hidden (`SidebarHiddenMainLayout`): after the traffic lights, its header at their height, down to the bottom.
- **The maximized header's bell button (`TerminalBellJump`) is shown only in a window without a rail**
  (`TerminalBellJump.shown`). Reason: the rail is visible now and its tile already shows the bell badge; two marks
  for one bell would compete, and the rail's tile is the place every other bell shows. Project windows always have a
  rail today, so the button is a fallback only.
- **Switching project while maximized: each project keeps its own layout.** The project switched to opens as it was
  (normal unless it was itself maximized); switching back finds the first one still maximized. Reason: Maximize
  Terminal is already per project (`terminalMaximizedProjects`); carrying it over would change and persist another
  project's layout without the user asking, and one ⇧⌘↩ there gives the same result.
