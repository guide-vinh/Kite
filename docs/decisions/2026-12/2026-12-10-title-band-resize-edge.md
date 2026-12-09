# The title band's resize edge belongs to AppKit's frame view; the sidebar divider stays out of the band
- **Date:** 2026-12-10
- **Author:** Supervisor (PO full authority 2026-11-24); recorded by Peer TITLEZOOM7

- **Context:** The guard `TitlebarBandHitTests` (6bac74ac) failed in the gate on e06f6675 (`build/gate-results/e06f6675…/gate.log`,
  "band 48: points that do not hit a window-drag view"): rows y 1 (every x), 8 and 11 (x 3, 9, 261, 1089, 1095) and 45
  (x 3 to 261, sidebar shown). ADR 2026-12-09-title-band-double-click-by-hit-test, BRIEF7.
- **Decision:**
  - y 1 and the top corners (x 3 and 9 at y 8 and 11, x 1089 and 1095 at y 8, x 1095 at y 11 of the 1100 pt window)
    are AppKit's frame view (`NSThemeFrame`, the window's `contentView.superview`): its resize edge, about 2-3 pt at
    the top and a larger square at each top corner. Shown by a hit test on a plain titled, resizable, full-size-content
    window with a toolbar and a window-drag view filling the content (an offscreen script, no Kite): `NSThemeFrame` at
    y 0.5, 1 and 2, the drag view from y 3; `NSThemeFrame` exactly at the corner points the gate listed, the drag view
    at x 15 / y 8 and x 1089 / y 11. The test now accepts the frame view (by identity) and names the hit view of every
    miss; `theTopEdgeIsTheFrameView` asserts it at the band's top centre. These points are outside the content and
    outside any control, so `TitlebarDoubleClickTarget.isEmpty` already counts them as title-bar chrome: the monitor
    runs the action read at the click there too (no code change for them).
  - x 261 at y 8, 11 and 45: `WorkspaceColumnSplitView`. Its divider is zero thick and its own hit area
    (`additionalEffectiveRectOfDividerAt`) already started below the drag band, but AppKit widens the divider's
    effective rect by a few points over the whole height. `WorkspaceColumnsCoordinator` now also implements
    `splitView(_:effectiveRect:forDrawnRect:ofDividerAt:)` and cuts it below the band, so the main panel's
    `FloatingPanelView` drag band gets the click there (a script with the same split view: the split view at 261 / 45
    before, the pane after). Below the band the gutter still resizes the sidebar.
  - y 45, x 3 to 255 with the sidebar shown: the sidebar header's top padding (the band reaches one panel gutter below
    the traffic lights' row, `TitlebarDoubleClickTarget.bandHeight`). `SidebarHeaderView` puts a `WindowDragStrip`
    `Layout.panelGutter` high behind the top of that padding.
- **Alternatives considered:** Start the test's rows below the resize edge (BRIEF7's first option): rejected, the
  frame view is accepted by identity instead, so the row still guards that nothing in the content covers the top
  edge. Pass the frame view's double click on to AppKit: rejected, AppKit would use the action it read at launch
  (the TITLEZOOM bug). Treat the divider in the band as a control: rejected, the coordinator's own hit area was meant
  to start below the band (its comment), so the widened rect was an accident.
- **Consequences:** A double click on the top 2-3 pt or a top corner runs the title-band action read at the click (as
  the rest of the band); a drag there still resizes the window (AppKit). macOS's edge double click (move that edge to
  the screen edge) is not offered on the top edge; not checked with a real pointer. The project rail's top padding
  below its traffic-light row is not covered by this test (the harness has no rail).
