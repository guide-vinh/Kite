# Every hosted test window drops its content when it closes
- **Date:** 2026-11-28
- **Author:** Peer for AGEXHAUST (Supervisor brief, PO full authority 2026-11-24); recorded by the Peer

- **Context:** A full local `make test` crashed the app test host after about 23–25 minutes with AttributeGraph's
  "precondition failure: exhausted data space", each time in a different hosted test (report G9, UX1, step 50,
  RV1-P3). AppKit keeps a test window that was on screen after it is closed (`ProjectWindowReleaseTests`), and the
  kept shell holds its content controller and so its whole SwiftUI graph. Since RV1-P3 only snapshot fixtures
  (`AppTests/Snapshots/`) dropped that controller; the hosted tests outside that folder kept the shipped teardown
  (UX1 review C m8), so their graphs piled up in AttributeGraph's one data table until it ran out.
- **Decision:** `HostingWindowFactory.makeWindow` (and so `SnapshotRenderer.window`) installs
  `ClosedWindowContentRelease` on every window it makes: one main-actor turn after `willClose`, a window that is not on
  screen again drops its `contentViewController` and `contentView`. The snapshot-only check in `SnapshotRenderer` is
  gone. `ProjectWindowReleaseTests` now expects the root hosting view to be released; only the kept `NSWindow` shell
  stays a known issue.
- **Alternatives considered:**
  - One test host process per group of suites: hides the growth instead of removing it, and is a gate design change.
  - A process-wide `willClose` observer for every window: would also strip the app's own scene and popup windows,
    which may be shown again after a close, so it could change what the tests check.
  - Closing and releasing differently in each test: many call sites, easy to miss in new tests.
- **Measured** (`vmmap`/`heap` on the test host): before, the app tests crashed after 4219 passed tests with
  AttributeGraph's zone at 1.0 GB virtual, 24.6 M live allocations (886 MB) and 12593 live hosting-view graphs; after,
  the whole run passed (3764 tests) ending at 256 MB, 4.5 M allocations (161 MB) and 391 graphs. On an 8-suite subset:
  124.7 MB and 2076 graphs before, 16.8 MB and 4 graphs after.
- **Consequences:** a test that closes a factory window and later inspects its content, or shows it again after the
  main actor turned, sees an empty window; reshowing before the turn keeps the content. Windows a test builds with
  `NSWindow(...)` directly are not covered; they host small AppKit content today. The app's own windows are unchanged:
  whether a closed project window keeps its graph in the shipped app is still a live check item (UX1).
