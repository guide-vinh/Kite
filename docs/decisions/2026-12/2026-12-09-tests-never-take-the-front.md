# Tests never take the front: an accessory test host, windows off screen, a hosted-only group
- **Date:** 2026-12-09
- **Author:** Peer TESTFOCUS (brief TESTFOCUS, Supervisor under PO full authority 2026-11-24); recorded by Peer TESTFOCUS

- **Context:** PO 2026-12-09: "khi chạy test có nhất thiết phải focus app lên không vì khi đó sẽ che các app khác"
  (running the tests brings the app to the front and covers the PO's other apps). `make test` launches Kite.app as
  the KiteTests host; a regular app launched that way is activated by its launch, and the ADR 2026-12-05 rule put
  test windows on the person's second screen, where they cover whatever is there. The brief asks for a measurement on
  the GitHub-hosted runner first (so the PO is not disturbed again), then a fix, then the same measurement.
- **Decision:**
  1. Measurement: `scripts/check-test-focus.sh` samples the front app every 0.5 s with read-only `lsappinfo front` /
     `lsappinfo info` (no Apple Events) and notes the test that was running then; `scripts/gate.sh` runs it around its
     blocking step and adds a report-only `test-focus` line (samples with a test host in front).
  2. The test host is an accessory app: `AppActivator.keepTestHostInBackground()`, called first in
     `KiteAppDelegate.applicationWillFinishLaunching`, sets `NSApp.setActivationPolicy(.accessory)` when
     `KITE_UNDER_TEST=1` (no Dock icon, no menu bar, not activated by its launch). `AppActivator` stays the one place
     that touches activation in App/. Outside the test host nothing changes.
  3. `make test` puts every test window wholly off screen on any number of displays (`TEST_HOST_SCREEN ?= offscreen`
     passed as `KITE_TEST_HOST_SCREEN` to the packages and `TEST_RUNNER_KITE_TEST_HOST_SCREEN` to the host), as the
     one-display hosted runner always did. `make test TEST_HOST_SCREEN=` restores the ADR 2026-12-05 second-screen rule.
  4. A test that truly needs the active app or a really key window carries `.hostedOnly`
     (`AppTests/Support/HostedOnly.swift`): skipped where `KITE_RUN_HOSTED_ONLY_TESTS` is not 1, with the note "hosted
     only: needs the active app"; `scripts/gate.sh` names each one in its summary. On a GitHub-hosted runner
     (`RUNNER_ENVIRONMENT=github-hosted`) the gate runs them alone after the measured blocking step, with the variable
     set, as a BLOCKING step; there they call `HostedOnly.activateHost()`. Nothing is dropped: they run there.
- **Alternatives considered:** `LSUIElement` in the Debug Info.plist: rejected, `make run` and the live-check copy use
  the Debug app and need a Dock icon and a menu bar. `.prohibited` activation policy: rejected, hosted-only tests must
  be able to activate the host on the runner. Deactivating the host from the test bundle after launch: rejected, the
  launch already took the front by then. Keeping test windows on the second screen: rejected, they still cover the
  person's apps there.
- **Consequences:** `make test` on the PO's Mac runs in the background. Hosted-only tests no longer run in the local
  gate; the hosted gate must be run for them (its summary lists them by name). Watch the `test-focus` line of every
  gate summary: any sample with a test host in front is a regression.
