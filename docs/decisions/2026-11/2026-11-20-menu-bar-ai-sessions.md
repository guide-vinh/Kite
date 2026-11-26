# Menu bar AI sessions (step 51; Supervisor decisions on the Lead's plan)
- **Date:** 2026-11-20
- **Author:** step 51; Supervisor decisions on the Lead's plan

- **`NSStatusItem` + transient `NSPopover` hosting SwiftUI**, owned by the composition root. Reason: the popover follows
  Kite's text sizes and can be rendered; an `NSMenu` cannot, and `MenuBarExtra` is not owned by the composition root.
- **Icon: three template images** (idle, working, needs you; needs you wins, then working). No count beside the icon;
  VoiceOver label carries the counts. Reason: a glance is enough, the menu bar stays narrow.
- **Rows only for tabs running an agent now**, grouped by project in rail order; an exited agent drops off at the next
  poll round. A bell mark on an agent tab reads "Needs you". Reason: Kite keeps no session history beyond the tab.
- **Row time = how long the current state has lasted** (before any change: since the agent was first seen).
- **Strings in a new `MenuBar.xcstrings`.** Reason: keeps the shared `Localizable.xcstrings` out of this step.
- **Focus:** opening the popover does not activate Kite or steal focus from the front app; Esc or a click outside
  closes it and focus stays where it was; one click on a row activates Kite with that project and tab. Settings →
  General → "Show AI sessions in the menu bar", default on.
