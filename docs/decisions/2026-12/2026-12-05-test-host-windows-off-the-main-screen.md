# The test host's windows open off the main screen
- **Date:** 2026-12-05
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the TESTHOSTSCREEN Peer

- **Context:** The PO works on the main screen (the built-in display, primary, menu bar); a DELL U2720Q is the
  secondary one. `make test` runs `KiteTests` hosted in the Debug `Kite.app` (`KITE_UNDER_TEST=1`), and the host's
  windows showed on the main screen in front of the PO's work (15:12: 740×460 at 514,177 and 640×480 at 120,362, the
  second one `ProjectSwitcherChooseTests`' source window). Two sources open them: the app's own scenes (Welcome at
  launch, project and Settings windows that tests open) and the ~40 test files that build `NSWindow`s and order them
  in. `AppActivator` already keeps the host from activating; the live-check copy already places its windows on the
  secondary screen (`2026-12-05-live-check-windows-on-secondary-screen.md`). PO rule: every test window goes to the
  secondary screen, the main screen stays free.
- **Decision:**
  - `TestHostScreenPolicy` (App/Services/LiveCheck, `#if DEBUG`, pure, `TestHostScreenPolicyTests`): the main screen
    is `NSScreen.screens[0]` (the primary, with the menu bar), not `NSScreen.main`, which follows the key window and
    would flip to the DELL as soon as a test window there became key. The target is the largest other screen; a
    window goes to the centre of its visible frame at its own size (clamped, `LiveCheckScreenPolicy.centred`). With
    the primary screen alone (the laptop on its own, a hosted runner) a window goes wholly outside every screen, to
    the right of them all (`offScreenGap`), at its own size. A window moves only when it touches a protected screen
    (the primary; every screen in the off-screen case), so a test's own frames on the target screen stand.
  - The live-check `LiveCheckWindowPlacer` now has a `Mode` (`liveCheck(displayID:)`, `testHost(forceOffScreen:)`);
    the copy's behaviour is unchanged. In the test host (`LiveCheckWindowPlacer+TestHost.swift`) it places every
    window at level floating or below (titled or borderless, and child panels such as a rail hint whose parent was
    never shown; sheets, full-screen windows and the status item are left alone) just before AppKit orders it in,
    through the same `order(_:relativeTo:)` exchange, the `beforeWaiting` observers and the screen notifications.
    `setFrame(_:display:)` is exchanged too: a frame that would put a shown window on the main screen (a test moving
    it, SwiftUI re-showing Welcome; the first full run saw Welcome there for one 0.5 s sample) becomes the target
    frame before AppKit applies it. Hidden windows are never moved (tests set and read
    frames of windows they never show). Order-in animations are off in the host's registration domain, as in the copy.
  - For the off-screen case `constrainFrameRect(_:to:)` is exchanged in the test host so that a frame touching no
    screen is kept (AppKit otherwise pulls a titled window back onto a screen when it is ordered in; measured: a
    window set at x 3632 came back at 2792). Frames that touch a screen are constrained by AppKit as before.
  - `KiteAppDelegate.applicationWillFinishLaunching` starts it, once per process and only when `KITE_UNDER_TEST=1`,
    before any scene opens a window. `KITE_TEST_HOST_SCREEN=offscreen` (passed as
    `TEST_RUNNER_KITE_TEST_HOST_SCREEN=offscreen make test`) forces the one-display rule on a Mac with two.
  - Release has none of it: everything is `#if DEBUG`, and `scripts/check-livecheck-hooks.sh` now also looks for
    `TestHostScreen`.
  - Swift packages: each kit test target that shows a window has a `TestWindowScreen` file (EditorKitTests,
    TerminalKitTests; the same rule, copied because kits do not depend on each other and CoreKit has no UI) whose
    `orderFront(_:regardless:)` sets the target frame before ordering in and again right after (AppKit pulls a
    titled window back onto a screen when ordering it), in the same main-actor turn. Every `orderFront` in the kits'
    tests goes through it; `TestWindowScreenTests` pins each copy.
  - `ProjectWindowFrameMatchTests` counts `setFrame` calls on a window it shows; its frames now start where the
    placer puts shown windows, so the placer adds no call.
  - A real `miniaturize(_:)` cannot be kept off the main screen: the Dock animates the window between its screen
    and the Dock, which sits on the main screen (sampled every 50 ms: 8 frames from 1393,499 down to 53×46 at
    1342,914). `ProjectWindowSwitcherTests` uses `MiniaturizedStateWindow`, which only reports `isMiniaturized` and
    records `deminiaturize(_:)`; `check-app-sources.py` (TestWindowScreen) fails any `.miniaturize(` or
    `.performMiniaturize(` in AppTests/ or a kit's tests, and any raw `orderFront`, `makeKeyAndOrderFront` or
    `orderFrontRegardless` in a kit's tests.
- **Alternatives considered:**
  - Leaving the test host's windows unordered with one display: tests that check visibility, key state, occlusion or
    hit testing need ordered windows. Rejected.
  - Fixing each test that opens a window: ~40 files plus the app's own scenes, and every new test would have to
    remember. Rejected.
  - Placing after ordering only: the copy's measurements showed each new window on the main screen for 35–250 ms.
    Rejected.
  - The app's swizzles in every package test process too: Swift Testing has no process-wide setup hook to install
    them from, and eight call sites take a plain helper. Rejected.
- **Consequences:** On a two-display Mac `make test` windows open centred on the larger non-primary screen; with one
  display they open off screen, where `window.screen` is `nil` and occlusion reports not visible. A test that needs a
  window at a fixed spot on the primary screen must set it after showing it or use a hidden window. If the DELL is
  unplugged during a run the rule switches to off screen at the next placement. A new package test that shows a window
  must call `TestWindowScreen.orderFront`, not `orderFront` itself (enforced by `check-app-sources.py`).
