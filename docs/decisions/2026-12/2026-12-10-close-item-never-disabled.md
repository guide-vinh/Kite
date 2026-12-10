# The routed ⌘W item is never disabled
- **Date:** 2026-12-10
- **Author:** Peer WELCOMECMDW (brief docs/slp/handoff/work/welcomecmdw/BRIEF.md); recorded by the Peer

- **Context:** 0.1.16 regression: ⌘W right after launch left the fresh Welcome window open (hosted row
  dockreopen/c08-none-known, runs 48445468951 and 48455586218; PASS on 0.1.15, run 48453465896). Since 28e7cd51
  (FIXBASICS) the routed item of `CloseCommands` owns ⌘W instead of the system Close. Its `.disabled(route == .none)`
  read `NSApp.keyWindow ?? NSApp.mainWindow` when SwiftUI built the commands at launch, before any window, and SwiftUI
  builds them again only when a focused value or the keymap changes. Welcome sets no focused value, so the item stayed
  disabled and ⌘W did nothing.
- **Decision:** `CloseCommands` drops `.disabled`; `CloseTarget.perform` reads the route at the action, and `.none` (no
  key or main window) does nothing. Test: `TerminalMenuTests.commandWItemIsEnabled` (hosted menu).
- **Alternatives considered:** an observable key-window tracker read by the commands body, so the item greys out with
  no window: more code, and whether SwiftUI's `Commands` re-evaluates on such a change cannot be checked off the
  hosted runner. Handling the window route in `CloseKeyMonitor`: would close Welcome from the key monitor but leave the
  File menu item dead.
- **Consequences:** with no window at all, File > Close stays enabled and does nothing (the system item would be grey).
