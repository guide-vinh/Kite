# A click on the Dock icon brings the project window back
- **Date:** 2026-12-09
- **Author:** Supervisor (brief DOCKREOPEN, PO report on 0.1.14); details and record by the Peer

- **Context:** Kite left the Dock click to the system. Hosted run 48211901427 on unchanged main dbadca0b, real clicks: a
  minimised project window stayed in the Dock while Settings was on screen, and after the project window was closed
  Welcome came instead of it. Alone, a minimised or hidden window did come back, with the menu bar icon on and off, so
  the icon's window is not the cause.
- **Decision:** `KiteAppDelegate.applicationShouldHandleReopen` asks `ProjectWindowRouter.reopenApp`, which follows the
  pure `AppReopenAction` (FR-PRJ-13). Open Kite ends in the same code. `ProjectWindowsModel` keeps the record of the
  window closed last; it comes back under a new window id through the launch restore's `addRestored`.
  - Welcome on screen does not count as a project window: the click replaces it with the project window closed last.
  - The closed window is remembered for this run only. After a quit with no window open, Kite starts with Welcome, as before.
  - A window whose last project was closed on the rail is not brought back: the project itself was closed.
- **Alternatives considered:** Own handler for the reopen Apple event, as for "open documents": not needed, SwiftUI
  passes the delegate call on and uses the answer (`swiftUIHandsTheClickToKite`). Reading `hasVisibleWindows`: it
  counts Settings, which is the defect.
- **Consequences:** A person who closed a project and waits on Welcome gets that project back by a Dock click.
