# ⌘W on the focused tab is caught by a local key monitor before the menu
- **Date:** 2026-12-09
- **Author:** Peer FIXBASICS3 (brief docs/slp/handoff/work/fixbasics/BRIEF3.md, CLAUDE.md 9.1 approval given there); recorded by the same

- **Context:** BASICS2 bug 1: ⌘W in an editor closed the project window. FIXBASICS moved the routed Close Tab item after New Item
  (`2026-12-09-command-w-item-after-new-item.md`); in the test host the item then held ⌘W, but in the hosted app (run 48245406813,
  row basics2/r01-cmdw) the menu showed Close Tab without a key and the system Close with ⌘W, so ⌘W still closed the window.
  Which item SwiftUI gives the key to is not under the app's control.
- **Decision:** `CloseKeyMonitor` (App/Services/Shared), a local key-down monitor for the keymap's Close Tab key, the third app-wide
  monitor next to double-⇧ and ⌘` (ADR 0034). It asks `CloseTarget` (the key project window's terminal and workspace) for the
  `CloseCommandRouter` route and consumes the key only when the route closes a terminal or editor tab; a route to the window passes
  the key on to the menu's Close. `CloseCommands` uses the same `CloseTarget`, so menu and key close the same thing. Installed by
  `KiteApp` from the first window, removed at termination (`KiteAppDelegate`).
- **Alternatives considered:** clearing ⌘W from the system Close item: the routed item can still lack its key, then ⌘W does nothing.
  A hidden alias item (`HiddenMenuAlias`): competes with the system item by menu order, rebuilt by SwiftUI at will. Overriding
  `performClose(_:)` on the window: the title bar button uses it too and would need the current event to tell them apart.
- **Consequences:** ⌘W no longer depends on SwiftUI's key assignment. The menu item stays for clicks and shows the route's label.
  Hosted rows basics2/r01-cmdw and fixbasics/a02-cmdw judge it with real keys.
