# A double click on the empty top band of a window runs the system's title-bar action, found by the window's hit test
- **Date:** 2026-12-09
- **Author:** Peer TITLEZOOM2 (Supervisor's brief TITLEZOOM, PO full authority 2026-11-24); recorded by the Peer

- **Context:** PO: "Double-clicking the top of the window (title bar or toolbar area) does not zoom the window." Kite's
  windows run their content under a transparent title bar (`fullSizeContentView`); the hosted control (run
  48322068298, `steps/titlezoom/c01-control.steps`) showed no point of the band zooming, also over the existing
  `WindowDragView`s, which AppKit lets move the window but not zoom.
- **Decision:** One app-wide local monitor for left mouse-downs (`TitlebarDoubleClickMonitor`, built in
  `AppEnvironment+TitlebarDoubleClick.swift`, installed and removed by `KiteAppDelegate` like the double-⇧ monitor).
  A plain double click in the band (title bar height, plus `Layout.panelGutter` in a window with a toolbar) runs the
  action System Settings gives (`TitlebarDoubleClickAction`, read from `UserDefaults.standard` at each click, never
  written) and is consumed, when the window's own hit test (`NSView.hitTest` from the frame view) finds a
  `WindowDragView` or title-bar chrome outside any `NSControl` (`TitlebarDoubleClickTarget.isEmpty`). Any other hit
  (a SwiftUI tab, button or pill answers as its hosting view; fields, editor, terminal, traffic lights) passes on.
- **Alternatives considered:** (1) The accessibility hit test (`NSWindow.accessibilityHitTest`) with control roles:
  rejected, SwiftUI answers it with a bare group when no assistive app runs, so a tab would zoom on most Macs
  (`TitlebarDoubleClickHitTestTests` showed `AXGroup` over a `Button`); on the hosted runner, where the harness is an
  assistive client, it would have passed. (2) `mouseDown` handling in `WindowDragView`: AppKit does not deliver the
  double click as a title-bar action there and handling it in the view risks running it twice where AppKit does
  (`WindowDragView` comment). (3) Fill as its own frame: a Kite window has no `windowWillUseStandardFrame`, so its zoom
  frame is the visible screen frame, which is what Fill gives.
- **Consequences:** The empty space must stay a `WindowDragView` (gutter band, strip space): a new header row in the
  band needs one behind its controls to zoom on a double click. Welcome and Settings are fixed size; Zoom does nothing
  there, as with a real title bar.
