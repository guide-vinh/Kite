# Clean gate on a self-hosted runner (CI1, CI2; Supervisor, PO-approved 2026-11-20)
- **Date:** 2026-11-21
- **Author:** CI1, CI2; Supervisor, PO-approved 2026-11-20

- **The clean gate runs in GitHub Actions on the PO's self-hosted macOS runner** (`.github/workflows/gate.yml`,
  `runs-on: [self-hosted, macOS, ARM64]`, the runner is registered to this repository only), triggered by a push to
  `gate/**` or `workflow_dispatch`. Agents push `gate/*` branches only (`scripts/gate-remote.sh`), never main, never
  force, and read the result with `gh`. Reason: this Mac's sandbox cannot fetch dependencies over SSH, and one shared
  runner serializes heavy gates (`concurrency: gate`) instead of the local heavy lock.
- **No secrets, no `pull_request_target`, `contents: read`, only `actions/checkout` and `actions/upload-artifact`,
  pinned to full commit SHAs** (v7.0.1, v7.0.2); checkout persists no credentials. Reason: the runner is the PO's
  machine; nothing a branch contains may reach a token.
- **The runner runs the same macOS and Xcode as the dev Mac** (macOS 27.2.1, Xcode 27.2, since 2026-11-21). The
  macOS 26 / Xcode 26 workarounds of the first CI branch (Swift 6.3 call-site fixes, the split menu commands, the
  Xcode 26 AppIntents warning wording, `--build-system swiftbuild`, warnings as errors only from Swift 6.4) are not
  taken over. Reason: they only served the older toolchain; main passes the full gate on Xcode 27.2 without them.
- **The workflow picks the newest Xcode ≥ 27 through `DEVELOPER_DIR`, installs only a missing Metal Toolchain,
  swiftformat or xcodegen, and runs `make` in a new session without a controlling terminal.** Reason: never
  `xcode-select -s` or sudo on the PO's machine; Xcode ships the Metal Toolchain as a separate component (SwiftTerm's
  `Shaders.metal` needs it); a runner started from a Terminal window stops `zsh -l -i` children with SIGTTOU/SIGTTIN,
  which timed out the real-shell tests (CI1 report).
- **The local gate stays as the fallback when the runner is offline.** A warning or failure that differs between the
  runner and this Mac is reported, not allowlisted, without a Supervisor decision.
