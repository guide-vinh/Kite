# Menu bar panel: a non-activating panel, not an `NSPopover` (step 51 P2; for the Lead's approval)
- **Date:** 2026-11-20
- **Author:** step 51 P2; for the Lead's approval

- **Decision:** the status item opens a borderless **non-activating `NSPanel`** (`MenuBarSessionsPanel`) under the
  icon, with the popover card's look drawn by SwiftUI, instead of a transient `NSPopover`. Everything else of the
  Supervisor decision stands (status item owned by the composition root, SwiftUI content with Kite's text sizes,
  renderable).
- **Reason:** the binding focus rules. A popover's window can take the keyboard only while Kite is active: without
  activating Kite, Esc never reaches it, and a click in another app does not close a transient popover (the same
  finding as `ClickPanelPresenter`: "an `NSPopover` took key, and the next click outside it only closed it"). A
  non-activating panel becomes key without activating Kite: the front app stays active with its menu bar, Esc closes
  the panel, a click in another app (global mouse-down monitor, no permission needed) or in a Kite window (the panel
  resigns key) closes it, and the front app gets the keyboard back on close.
- **Trade-off:** no popover arrow; the card sits 4 pt under the menu bar, centred on the icon and kept inside the
  screen.
