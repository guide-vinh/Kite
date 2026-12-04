# Live-check copy windows open on a secondary screen, the main display stays the PO's
- **Date:** 2026-12-05
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the SECONDSCREEN Peer

- **Context:** The PO asked to "run the Kite test apps on the secondary display, leave the main display for me to
  work". The dev Mac has the built-in Color LCD (main, menu bar) and a DELL U2720Q 4K (secondary). The live-check
  copy (`KiteAgentCheck`, `<Kite's id>.agentcheck`) opened every window where AppKit put it: on the main display, in
  front of the PO's work. Background mode (live checks while the person works, 2026-12-03) already sends no
  window-server input and never activates the copy; its windows were still in the PO's way.
- **Decision:**
  - The harness picks the target screen at every launch of the copy (`ScreenReader`, `ScreenSelection`,
    `ScreenChoice` in `scripts/live-check`): the largest screen that is not `NSScreen.main` (for the window-less
    harness, the screen with the menu bar). `KITE_LIVE_CHECK_SCREEN=main|secondary|<index>` overrides it (index into
    `NSScreen.screens`; a bad value or an index out of range refuses the launch). With one display (the laptop alone,
    a GitHub-hosted runner) the target is the main screen and nothing is passed.
  - When the target is not the main screen the copy is launched, in every run mode, with
    `-KiteLiveCheckScreen <Quartz display id>` next to `-KiteLiveCheckHook`. In the copy's Debug build
    `LiveCheckWindowPlacer` (App/Services/LiveCheck, `#if DEBUG`, started only for the copy's bundle id and the
    argument, `LiveCheckScreenPolicy`) centres each titled top-level window (project windows, Welcome, Settings, a
    stand-alone panel) on the target screen's visible frame at its own size, clamped to it. A window that already
    lies wholly on the target screen when it first shows is left where it is (a window torn off there by a drag stays
    at the drop); afterwards a window is put back only when its centre leaves the target screen, so a check's own
    moves and resizes on that screen stand. Sheets and child windows follow their parent; full-screen windows are
    left alone. The placer only sets frames: it never orders a window front, makes it key or activates the app, so
    background mode takes no focus.
  - So that no window shows on the main display even for a moment, the placer moves a window just before AppKit
    orders it in: in the copy only, `NSWindow.order(_:relativeTo:)` is exchanged once with a method that posts
    `LiveCheckWindowPlacer.willOrder` and then calls AppKit's own (`LiveCheckWindowPlacer+Order.swift`). Two
    `beforeWaiting` run-loop observers (just before Core Animation's commit, and last) and the occlusion / screen
    notifications catch anything else. The copy also registers `NSAutomaticWindowAnimationsEnabled = NO` in its own
    registration domain (nothing written to disk): an order-in animation kept drawing at its starting place after a
    move. Measured with `CGWindowList` every 20 ms: placing after ordering left each new window on the main display
    for 35–250 ms (5 s once, at a relaunch with no events); with the ordering hook, 0 of the samples.
  - Release builds have none of it: `scripts/check-livecheck-hooks.sh` now also looks for `LiveCheckScreen` and
    `LiveCheckWindowPlacer` (types and the launch argument), and its test proves a build holding only the screen
    argument fails `absent`.
  - Checks read the window's real frame on whatever screen it sits on. AX frames, `kCGWindowBounds` and CGEvent
    locations are Quartz global coordinates (origin top-left of the primary screen), `NSScreen` frames Cocoa ones
    (origin bottom-left of the primary screen): `ScreenCoordinates` converts with the primary screen's height and
    finds the screen holding a frame. `42.7` (`TerminalDividerCheck`) used the first screen's visible frame to
    move the window to the top; it now uses the visible frame of the screen the window is on. Screenshots go by
    window id and crops scale by image width over window width, so a secondary screen with another scale needs no
    change. The separate `ux1` harness is unchanged (it opens nothing on its own screen logic).
  - Real-pointer checks (`DT.pointer`, the idle-window rows) still move the PO's pointer even on the secondary
    screen: the cursor is one for all displays. They belong on the GitHub-hosted runner (one display; see
    `2026-12-05-hosted-real-pointer-checks.md` on branch `worktree-agent-a7e6425caca05b3e4`); locally only background
    checks run, and a classic pointer check runs on the dev Mac only when the PO has been idle (HID idle ≥ 20 s).
- **Alternatives considered:**
  - Moving the copy's windows from the harness by `AXPosition` after they appear: the window shows on the main
    display first (a flash in front of the PO) and every new window (Settings, a sheet's parent, a torn-off tab)
    would need its own watcher in the harness. Rejected.
  - Placing only after a window is on screen (`NSApplication.didUpdateNotification`, run-loop observers): measured
    above, each new window still showed on the main display. Kept as the fallback, not as the mechanism.
  - Passing a frame instead of a display id: a frame goes stale when the displays are rearranged; the id is looked up
    in the copy each time. Rejected.
  - Centring every window on first show even when it already lies on the target screen: a drag-out window (DT) would
    jump away from its drop point and fail its check. Rejected.
- **Consequences:** On a Mac with more than one display, every live-check run puts the copy on a non-main screen
  unless `KITE_LIVE_CHECK_SCREEN=main`. A check that needs a specific screen must read the window's screen
  (`ScreenReader.screen(holding:)`), never `NSScreen.screens.first` or `NSScreen.main`. If the target display is
  unplugged mid-run the placer stops placing (windows stay where AppKit puts them) until it is back. The copy's
  windows open without animation on a multi-display Mac. A drag-and-drop session's overlay window (layer 500,
  spanning every display, transparent) is the system's, not a copy window on the main display.
- **Evidence (2026-12-05, this Mac: built-in Retina main 1512×982 pt, DELL U2720Q right of it 1920×1080 pt):**
  background run of `TT.move LF.chat HUB.dash AB.term` PASS 4, focus takes 0, every layer-0 window of the copy
  wholly on the DELL in every 20 ms `CGWindowList` sample (`build/evidence/SECONDSCREEN/20261205-0159`); classic
  `DT.pointer` with the PO idle 38 min, PASS, window at 1922,131 on the DELL (`…/20261205-0200`).
