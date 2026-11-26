# Settings: the tab bar takes the default focus; the title bar stays transparent on every showing (ST2, Peer design choice)
- **Date:** 2026-11-19
- **Author:** ST2, Peer design choice

- **The Settings tab bar is one keyboard stop and the window's default focus.** Root cause: SwiftUI gives a window's
  default focus to its first focusable view, which was General's "Show hidden files" switch; its `@FocusState` ring
  (`SettingsFocusRing`) then showed as soon as Settings opened. The tab bar is now focusable (no focus effect) and comes
  first, so it takes that focus and no control draws a ring at open. The arrow keys move the tab selection there (the
  selected chip shows it, so the bar is not a dead stop and needs no ring); Search Everywhere's navigation still focuses
  a control with its ring. Chosen over making the window itself first responder: with that, Tab did not move into the
  pane in the hosted tests. Tab traversal into the pane follows the system's Keyboard navigation setting, as before.
- **`WindowChromeView` re-applies the chrome when `titlebarAppearsTransparent` is turned off.** Root cause: SwiftUI
  reuses the Settings window and, when it shows it again, turns `titlebarAppearsTransparent` back off; no new move to a
  window or layout pass followed, so the title bar drew its own background (`NSTitlebarBackgroundView`), a lighter
  band over the shell in light mode (#F9FBFE over #D8EAFA). The view now observes that property as it already did
  `titleVisibility`. `SettingsWindowTitlebarTests` checks the band against the tab row (sRGB window, light and dark).
