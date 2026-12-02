# The gate runs on GitHub-hosted macOS (image label xcode-27), not on the PO's self-hosted runner
- **Date:** 2026-12-02
- **Author:** PO ask ("target sang runner của github luôn đi"), brief HOSTEDGATE; recorded by the HOSTEDGATE Peer

- **Context:** The repo is about to go public. A self-hosted runner on a public repo lets outsiders aim code at the
  PO's MacBook. Supersedes `docs/decisions/2026-11/2026-11-21-clean-gate-on-a-self-hosted-runner.md` (the runner part
  only; what blocks and what only reports is unchanged).
- **Decision:** `.github/workflows/gate.yml` runs on `runs-on: xcode-27`, GitHub's Xcode 27 arm64 image
  (actions/runner-images `images/macos/xcode-27-arm64-Readme.md`, checked 2026-12-02: macOS 27.0.1, image 20261123,
  Xcode 27.0 / 27.1 (default) / 27.2, SwiftFormat 0.64.7, no XcodeGen). It is a versioned image label, not
  `macos-latest`; no macos-26/macos-15 image ships Xcode 27. The existing "Select Xcode" step picks the newest Xcode
  >= 27 (27.2) through `DEVELOPER_DIR`; Bootstrap installs XcodeGen with Homebrew (and the Metal Toolchain if
  missing). Triggers (push `gate/**`, workflow_dispatch), `permissions: contents: read`, no secrets, pinned action
  SHAs, the per-ref concurrency group, the 90-minute timeout, the skipped timing-budget tests and the report-only
  steps are unchanged. `scripts/gate-remote.sh` is unchanged.
- **Alternatives considered:** Keep the self-hosted runner and restrict it (not safe for a public repo: any fork PR or
  pushed workflow could target it). `macos-26` / `macos-latest` (Xcode 26 only; Kite needs Xcode 27). The
  `xcode-27-xlarge` larger runner (paid per minute even on a public repo; the standard runner is enough). Installing
  Xcode on another image (slow, fragile).
- **First hosted runs (2026-12-02):** runs 46872854004 and 46879524127 failed on test-suite problems the slow 1x VM
  exposed, not on setup (Xcode 27.2 selected, XcodeGen brewed, lint/pins/warnings passed). Each was fixed in tests:
  a grace-period race in a ProcessKit stdin test; Kite session tests read the machine's Reduce Motion (on in the
  image), now a `KiteTerminalSeams.reduceMotion` seam; the cacheDisplay pixel test pinned 2x on a 1x display; and
  unbounded Swift Testing parallelism let real-shell tests hit their 60 s limit behind ~1000 tests' main-actor work,
  now `make test` sets `SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH` to `TEST_PARALLEL_WIDTH` (active CPU count).
  A local proof under `taskpolicy -b` with Reduce Motion forced on (2026-12-02, HOSTEDGATE-2) found four more app
  tests reading the machine's Reduce Motion through SwiftUI; `HostingWindowFactory` now hosts with
  `_accessibilityReduceMotion = false` and the bell fixture sets `bellReduceMotion`. The app's tests take the width
  too, but KiteTests is not parallelizable in the scheme, so they already ran one at a time. These test fixes land
  on main first (branch `testfix2`); this branch only switches the runner.
  The PO stopped further hosted runs (private-repo minutes nearly used): `runs-on: xcode-27` lands now and gates run
  on hosted runners once the repo is public; until then the Supervisor gates on the self-hosted runner from a
  separate branch.
- **Consequences:** Until the repo is public, hosted macOS minutes count x10 against the plan's included minutes
  (a ~30-minute gate costs ~300 minutes); after it goes public, standard hosted runners are free. The hosted image
  is macOS 27.0.1, not the dev Mac's 27.2.1; SwiftFormat is 0.64.7 vs 0.64.4 (a report-only warning). The local gate
  is the fallback only when Actions cannot run. The PO unregisters the old self-hosted runner by hand
  (repo Settings > Actions > Runners > Remove, then `./config.sh remove --token <token>` in the runner folder on the
  MacBook, and stop/uninstall its service with `./svc.sh stop && ./svc.sh uninstall` if one was installed).
