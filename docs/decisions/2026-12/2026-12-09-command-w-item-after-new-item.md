# The routed ⌘W item sits after File > New Item, and its window label reads Close Window
- **Date:** 2026-12-09
- **Author:** FIXBASICS Peer, under the Supervisor's brief (PO full authority 2026-11-24); recorded by the Peer

- **Context:** BASICS2 bug 1: ⌘W with the caret in an editor, and in a terminal, closed the whole project window. In
  the test host on macOS 27 the File menu held only the system Close (`performClose:`) with ⌘W: an item of
  `CommandGroup(replacing: .saveItem)` is never added there, and the system Close is not part of `.saveItem`.
- **Decision:** `TerminalCommands` puts the routed item in `CommandGroup(after: .newItem)`. SwiftUI then takes ⌘W from
  the system Close, which stays without a key (with its ⌥ alternate Close All). The routed item reads Close Tab or
  Close Window (`terminal.menu.closeWindow`), so the two Close items differ. `TerminalMenuTests` checks that ⌘W is
  not `performClose:` and that Close comes before Save.
- **Alternatives considered:** Hiding the system Close from AppKit (a hidden-item hook like `HiddenMenuAlias`): SwiftUI
  rebuilds its menus and the hook would have to follow every rebuild; not needed once the key moved. Replacing
  `.importExport` or `.saveItem` with an empty group: measured, neither removes the system Close.
- **Consequences:** The File menu shows Close Tab ⌘W (or Close Window ⌘W) and a plain Close. Watch a later SDK that moves
  the system Close again: the test fails first.
