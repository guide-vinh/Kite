# Rendering tests do not block the gate; they run once in a report step
- **Date:** 2026-12-03
- **Author:** PO ("về gate thì nên chỉnh sửa build và test rồi chứ em cho chạy chuẩn UI 100% thì tốn thời gian và vô ích
  vì không thể nào có máy dev giống máy runner được"), brief GATELEAN; recorded by the GATELEAN Peer

- **Context:** The blocking step of `scripts/gate.sh` ran every test except the timing-budget ones. About a third of
  the app test time went to tests judged on rendered pixels or on the machine's display and fonts: captures of hosted
  windows, pixel probes and diffs, contrast read on a render, layout audits of rendered windows, terminal columns from
  live font metrics. Their verdicts differ between machines (the hosted-runner attempt,
  `2026-12-02-the-gate-runs-on-github-hosted-macos.md`), so they cannot be a fair blocking check. Amends
  `2026-11/2026-11-21-the-gate-is-build-test-the-rest-is-report-only.md`.
- **Decision:**
  - New tag `.rendering` with the condition `.runsRendering` (`RenderingTest.swift` in AppTests/Support,
    EditorKitTests and TerminalKitTests), the same pattern as `.timingBudget`/`.runsTimingBudget`. Disabled where
    `KITE_SKIP_RENDERING_TESTS` is set. On a suite where every test renders, the traits sit on `@Suite`; in a mixed
    suite only on the rendering tests. At this commit: 109 suites and 35 single tests in 135 files.
  - `scripts/gate.sh`: the BLOCKING step sets `KITE_SKIP_RENDERING_TESTS=1` (and `TEST_RUNNER_…` for xcodebuild) next to
    the timing skip and prints its wall time. A new REPORT step `rendering` runs the suites that hold rendering tests
    once (the timing-budget tests skipped) and reports passed/failed counts and the failed tests. It never changes the
    exit status. The counts include the untagged tests of mixed suites.
  - `scripts/check-rendering-tags.sh` (self-test `scripts/test-check-rendering-tags.sh`, in `make test-ci-scripts`,
    part of `make test`): every test file that uses a pixel helper carries the tag or is listed in
    `scripts/rendering-exempt.txt` with a reason; tags and conditions pair up; exemptions do not go stale.
  - Not tagged on purpose: pure model and layout-math tests; tests on synthetic bitmaps or elements the test builds
    itself (exempt list); Kite's own terminal renderer drawn into an `OffscreenCanvas` at an explicit scale (no window,
    no display dependence), so the renderer stays covered by the blocking step.
  - Plain `make test` still runs everything.
- **Measured on this Mac** (one `scripts/gate.sh` run each, the other heavy slot busy in both): blocking step 1761 s
  before (457ec7e2, log integ6, 12:28:25–12:57:46) and 895 s after (653d3a96, 14:05:07–14:20:02); the app test run
  1337 s before, 486 s after. The rendering report took 819 s, so the whole gate.sh run is about the same
  (1853 s before, 1807 s after): the gain is a faster blocking verdict, not a shorter run.
- **Alternatives considered:** dropping the rendering tests from the gate altogether (rejected: their failures should
  still be seen once per gate); tagging by file only (rejected: mixed suites would lose blocking coverage of their pure
  tests); a fixed list of suites in gate.sh (rejected: drifts; the guard keeps the tag honest).
- **Consequences:** a rendering failure in the report is still fixed before a merge, as for lint or warnings. New
  pixel tests need the traits, or the guard fails `make test`. Watch the report's failure list after UI work.
