# ⌃⌥⌘D outside the Coordinator's window goes to the Coordinator with its dashboard shown
- **Date:** 2026-12-04
- **Author:** Peer (audit 0.1.10 D4 brief from the Supervisor, PO full authority 2026-11-24); recorded by the Peer

- **Context:** Audit 0.1.10 D4: Window → Coordinator Dashboard (⌃⌥⌘D) was disabled in every window but the hub's, so
  the key did nothing and said nothing there (`ProjectRailCommands`).
- **Decision:** The item is enabled in every project window. In the hub's window it shows or hides the panel as
  before; anywhere else `HubDashboardViewModel.dashboardKey(from:)` marks the panel shown for the hub and the item runs
  Window → Coordinator's flow, so the Coordinator's window comes forward with the dashboard open, or the Coordinator
  introduction asks for a hub folder when none is set.
- **Alternatives considered:** a beep or notice ("Open the Coordinator first"): feedback, but one more step for the
  user; toggling the hub's panel from afar: changes a window the user cannot see.
- **Consequences:** ⌃⌥⌘D always does something visible. The live-check hook keeps its hub-only route.
