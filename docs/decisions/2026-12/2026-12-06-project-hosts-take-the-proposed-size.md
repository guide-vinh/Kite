# The window's project hosts take SwiftUI's proposed size (no Auto Layout fitting)
- **Date:** 2026-12-06
- **Author:** BOARDCLICK Peer (PLAN-021 track 3, A8), recorded by the Peer

- **Context:** A8 "board row click → its terminal focused within 0.1 seconds" (`Limits.attentionJumpBudget`) failed
  on the hosted runner (runs 47580893572, 47590380168: single clicks up to 256 ms). The first Accessibility read after
  the click came back only after 70–250 ms: the copy's main thread was busy with one window update. A Time Profiler
  trace of 10 board-row opens on this Mac (background copy) showed about a fifth of the main thread's samples in
  `AppKitPlatformViewHost.fittingSize` → `systemLayoutSizeFittingSize` → `_populateEngineWithConstraintsForViewSubtree`:
  SwiftUI measured `ProjectSlotHost`'s `NSHostingView` (every kept project of the window) and, inside it,
  `WorkspaceColumnsView`'s `NSSplitView` with Auto Layout, loading the constraints of every view of the project into
  a fitting engine on each layout.
- **Decision:** `ProjectSlotHost` and `WorkspaceColumnsView` implement `sizeThatFits(_:nsView:context:)` and take the
  proposal (`replacingUnspecifiedDimensions(by: .zero)`). Both already fill their area; the window's minimum size
  stays `ProjectWindowSlot`'s explicit frame. `TerminalNotificationRouter.open` is timed by `FocusJumpTimer`
  (signpost interval `FocusJump`, Debug log line "Focus jump: … ms" with numbers only; the hosted live-pointer run
  saves those lines as `focus-jumps.txt`). For measuring on the PO's Mac without taking focus, the harness passes
  `-KiteLiveCheckBackground` to the copy in background mode, and `AppActivator` never activates that copy
  (`LiveCheckHookPolicy.isBackgroundCopy`, Debug only); `openrow` then runs in background mode too.
- **Alternatives considered:** relaxing the budget or judging a median (not allowed without the PO); focusing the
  terminal synchronously before the update (the Accessibility read is answered after the run loop turn anyway, so
  the update's cost stays in the measure); dropping the card's fade-out (the profile showed no cost there).
- **Consequences:** In-process jump on this Mac (background copy, 10 opens): before min 20 / median 39 / max 49 ms,
  after min 19 / median 28 / max 35 ms. Any new `NSViewRepresentable` that fills a large area should take the
  proposal the same way; a representable without `sizeThatFits` is measured with Auto Layout.
