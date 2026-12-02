# The gate refuses runners older than macOS 27
- **Date:** 2026-12-02
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the GATEOS Peer

- **Context:** A second self-hosted runner (label mbpm1) runs macOS 26.6.2; gates there failed about 20 minutes in at TerminalKit font/pixel tests because system font metrics differ. Kite builds, tests and releases on macOS 27.2 (brief GATEOS).
- **Decision:** `.github/workflows/gate.yml` gets a "Check macOS version" step right after checkout that reads `sw_vers -productVersion` and fails at once with `::error::gate: this runner runs macOS <v>; the gate needs macOS 27 or later (the release environment)` when the major version is below `MACOS_MIN_MAJOR` ("27").
- **Alternatives considered:** Restricting `runs-on` labels to the macOS 27 runner (rejected: ties the gate to one machine's labels); skipping the font/pixel tests on older macOS (rejected: the gate would pass on an environment Kite never ships from).
- **Consequences:** A run that lands on an older runner fails in seconds with a clear message; push the gate again to reach a macOS 27 runner. No shell test: `scripts/test-gate-remote.sh` does not cover workflow text.
