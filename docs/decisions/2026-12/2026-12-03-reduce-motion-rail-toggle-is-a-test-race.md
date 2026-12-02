# Reduce Motion's narrower sidebar after a rail expand is the width rule, not a bug: the test waited too little
- **Date:** 2026-12-03
- **Author:** Peer RMSIDEBAR (PO full authority 2026-11-24, decided by the Peer per its brief); recorded by the Peer

- **Context:** HOSTEDGATE-2 found `ProjectRailToggleLayoutTests.toggleKeepsTheStoredSidebarWidth` failing on a
  machine with Reduce Motion on: after expanding the rail the sidebar column was 220 pt, not the stored 260 pt, while
  the animated path showed 260 pt. Brief RMSIDEBAR asked for the cause and an app fix.
- **Decision:** No app change. Measured in the test window (1100 pt wide): with the rail expanded (212 pt column) the
  split view is 888 pt, and `SidebarWidthRule` (UX2-01: the sidebar gives way so the main area keeps
  `Layout.mainAreaTerminalWidth`, 680 pt) lays the stored 260 pt out at the 220 pt minimum. The animated toggle ends at
  the same 220 pt once the spring settles; the old test passed only because it checked before the animation had moved
  anything. Both paths store nothing and return to 260 pt on collapse. The test now runs Reduce Motion injected false and
  true (`\._accessibilityReduceMotion` on its content) at the default width and at a width with room for the expanded
  rail, the stored width and the terminal's width, and waits for the split view to settle at the window width minus the
  rail column before comparing against `SidebarWidthRule`. Terminal maximize and sidebar show/hide have no Reduce Motion
  branch (the rail's column animation is keyed on `isExpanded` only; `setSidebarVisible` is never animated).
- **Alternatives considered:** Keep 260 pt when the rail expands in a narrow window: rejected, it breaks UX2-01 (the
  terminal would drop below its width) and `expandingAtTheMinimumWindowWidensItAndNothingClips`.
- **Consequences:** Other hosted-window layout tests that compare widths right after an animated change may race the
  same way; compare against the settled layout.
