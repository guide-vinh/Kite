# Hosted-only tests are chosen by evidence; the focus sampler counts only Kite's own test host
- **Date:** 2026-12-10
- **Author:** Supervisor (brief TESTFOCUS3, PO full authority 2026-11-24); recorded by Peer TESTFOCUS3

- **Context:** ADR 2026-12-09-tests-never-take-the-front made the test host an accessory app that is never activated
  and created `.hostedOnly` with no test in it. The merge of `testfocus` into main 7030ea74 (0df6e3f1) failed its local
  gate on `EditorAreaTerminalTabsHostedTests.aTerminalMovedToTheRightPaneKeepsThePaneFocusAndTheKeyboard(byDrop:)`:
  the moved terminal never became the window's first responder. The same test failed once before in a local gate
  (dbb77249). The same gate's `test-focus` line counted 240 samples of another project's app (an xcodebuild product
  under `/Build/Products/`) as "a test host in front".
- **Decision:**
  1. A test is hosted-only when it needs the key window or the active app and there is evidence: a failure with the
     test host in the background, or a failure in the runner probe (the key-window and first-responder suspects,
     `*Hosted*` and `*Focus*` suites that use `firstResponder`, `keyWindow`, `isKeyWindow` or `makeKey`, 28 suites,
     run 5 times on the hosted runner as `make test` runs them). The probe (run 48441404487) passed all 92 tests of
     the 28 suites 5 times out of 5, so the only test with evidence is
     `EditorAreaTerminalTabsHostedTests.aTerminalMovedToTheRightPaneKeepsThePaneFocusAndTheKeyboard(byDrop:)` (failed
     in the local gates dbb77249 and 0df6e3f1, never on the runner): it is the one hosted-only test. The list is
     `hosted-only-tests.txt` of the TESTFOCUS work folder and `scripts/gate.sh hosted_only_tests`. A hosted-only test
     calls `HostedOnly.activateHost()` first.
  2. `scripts/gate.sh` names a parameterized hosted-only test with its argument labels (`f(byDrop:)`), as
     `-only-testing` and the Swift Testing log name it (self-test `scripts/test-gate-hosted-only.sh`).
  3. `scripts/check-test-focus.sh` counts only Kite's own test host: the executable in this checkout's DerivedData
     folder (`scripts/derived-data-path.sh <root>`), in this checkout (a package's `.build`), or an xctest /
     swiftpm-testing-helper whose command line names this checkout. Every other front app is listed as "other apps in
     front" with its count.
- **Alternatives considered:** marking every test that touches `firstResponder` hosted-only: rejected, first responder
  of a non-key window works in the background host and about 60 files use it, all green on the runner; widening the
  test's poll timeout: rejected, it would relax the test without knowing the cause.
- **Consequences:** the hosted gate must run for the hosted-only tests (its summary names them). A new flaky focus test
  in a local gate is moved by the same rule, with the failing gate named in a comment on the test.
