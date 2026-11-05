# 0035 — Floating Glass: one glass shell, floating panels, and Kite's own workspace split view
- **Status:** Accepted (pending Supervisor review of step 27 round 2)
- **Date:** 2026-11-05

## Context
- The user picked UI direction 1, "Floating Glass" (step 27, 2026-11-05).
- The visual spec is `../design/floating-glass/spec.md` (Fable): 11 glass tokens, the shell, floating panels, chips
  and level-3 cards. The implementation order is `handoff.md`.
- `NavigationSplitView` painted its own sidebar surface and a system-grey divider that no public API removes. It also
  tied the project rail to the sidebar column, so hiding the sidebar tool window hid the rail. That goes against the
  user decision "rail collapsed, always visible".

## Decision
- **One glass shell.**
  - It is one `NSVisualEffectView` (`.underWindowBackground`, `.behindWindow`) under the whole window, with
    `SidebarTint` at 0.30 and the `ShellGlow` gradient on top.
  - It falls back to the flat `ShellBackground` when the system Reduce Transparency is on or when Kite's own
    Transparency setting is off (default on).
  - High Contrast has no material and no glow.
- **Floating panels.** The editor and the terminal are panels with:
  - 8 pt gutters and radius 10;
  - an inner `PanelStroke`;
  - two shadows on a sibling layer: contact y1 b3 and ambient y4 b12, rising to y10 b28 when focused, animated over
    150 ms (instant under Reduce Motion).
- **Kite's own split view replaces `NavigationSplitView`.**
  - It is an `NSSplitView` subclass (`WorkspaceColumnSplitView`) driven by `WorkspaceColumnsCoordinator`.
  - The divider is invisible, with zero thickness. Its drag area lies in the gutter.
  - The rail is a shell column outside the split, so it stays visible whether or not the sidebar is shown.
  - The step-25 tool-window behaviour is kept and tested on the coordinator:
    - hide and show;
    - the stored width;
    - retry-until-widened;
    - hold-while-hidden.
  - These step-25 helpers, written only for `NavigationSplitView`, are removed: `SplitViewDividerPositioner`,
    `SplitViewDividerRequests`, `SplitViewWidthRetry` and the divider hider.
- **Chips and cards.**
  - Selected editor tabs, terminal pills, navigator items and Settings tabs are raised chips.
  - The popups are level-3 cards: Search Everywhere, Quick Open, Recent Files, Go to Line and Find in Files.
  - Every number lives in named constants: `Layout`, `Layout.Radius`, `Elevation`, `Timing` and `Typography`.

## Alternatives
- **Keep `NavigationSplitView` and hide its divider subview by alpha.** We did this as a temporary step
  (Piece B, M1). It relies on AppKit-owned views and needs a second material view.
- **Directions 2 "Kite String" and 3 "Ink Frame".** The user did not pick them.
- **A gradient instead of real vibrancy.** Rejected: the Supervisor asked for real `NSVisualEffectView` material.

## Consequences
- **Performance** (the opt-in `make perf-frames` harness): idle CPU, editor scroll and terminal stream stay within
  run-to-run noise of the pre-glass baseline. Launch on a renamed copy: median 242 ms.
- **Renders** cannot show shadows or vibrancy (`cacheDisplay`). Pixel tests use the flat path.
- **Not verified live:** there is no Screen Recording permission in the agent environment. The glass over a real
  desktop, hover states and drag-and-drop need the user's eye.
- **Deviations from the spec** are listed in `../design/floating-glass/spec.md` §15.
