# 0002 — SwiftTerm v1.19.0 pinned by commit SHA, reviewed plugin, `make audit`
- **Status:** Accepted
- **Date:** 2026-10-28

## Context
- CLAUDE.md §2: the only third-party dependency is SwiftTerm, "pinned to an exact version".
- The terminal (`TerminalKit`) relies on two SwiftTerm APIs, checked in the v1.19.0 source:
  - `LocalProcessTerminalView.startProcess(executable:args:environment:execName:currentDirectory:)`
  - `LocalProcessTerminalViewDelegate.processTerminated(source:exitCode:)`
- §6: the app makes no network calls; dependency checks are dev-time only.

## Decision
- **Version v1.19.0**, the latest stable 1.x release (2026-08-18). It includes the 1.18.0 fix for "dropped
  child-exit event for fast-exiting processes".
- **Pinned by commit `464df5207fc2432e16c9a23abe538187196daf5f`** (`.package(url:revision:)` in
  `Packages/TerminalKit/Package.swift`), not by `exact:` version. A tag can be moved to other code; a commit cannot.
- **Transitive dependencies:**
  - `swift-argument-parser` 1.8.2 (`6a52f3251125d74daf04fcbd5e6f08a75d074382`) is resolved because SwiftTerm's CLI/sample
    targets declare it; it is not linked into Kite.
  - `swift-docc-plugin` is declared by SwiftTerm but SwiftPM did not resolve it.
- **Build plugin:** SwiftTerm runs one build-tool plugin, `SwiftTermBuildInfoPlugin`. Reviewed at this commit
  (per DECISIONS): read-only `git` commands inside the SwiftTerm checkout, writes a Swift file with branch/tag/commit
  strings, no network, nothing read outside the checkout. Builds therefore pass `-skipPackagePluginValidation`.
- **`make audit`** (dev-time only, uses the network):
  1. `git ls-remote` checks that tag `v1.19.0` still points at the pinned SHA;
  2. queries OSV by package name + version (`ecosystem: SwiftURL`) and fails if `"vulns"` appears.
- **Prerequisite:** SwiftTerm compiles a Metal shader, so Xcode's Metal Toolchain component is required
  (`xcodebuild -downloadComponent MetalToolchain`, about 840 MB).
- Approved by the user on 2026-10-28.

## Alternatives considered
- **v1.20.0** — rejected: flagged as a prerelease ("one last release before we land the breaking changes").
- **v1.99.x** — rejected: a 2.0 preview that changes APIs.
- **`exact:` version pin** — rejected: a tag can be moved; a commit SHA cannot.
- **OSV query by commit** — rejected: OSV does not index SwiftTerm by commit; a commit query for the vulnerable
  1.0.7 returned `{}`. The package+version query was verified to flag 1.0.7.

## Consequences
### Positive
- The resolved code cannot change under the same pin; `make audit` detects a moved tag.
- Known advisory CVE-2022-23465 / GHSA-jq43-q8mx-r7mq (title-reporting escape → command injection) was fixed in
  1.2.0, so it does not affect 1.19.0; OSV returns no advisories for 1.19.0 (per DECISIONS). See ADR 0013.
### Negative
- Deviation from the literal wording of §2 ("exact version"): the pin is a commit, the version is tracked in the
  Makefile (`SWIFTTERM_VERSION`) and a comment.
- `-skipPackagePluginValidation` applies to the whole build; a future plugin would also skip the prompt. Any
  dependency change must re-review plugins.
- Contributors need the Metal Toolchain download.
### Follow-ups
- Lock enforcement: ADR 0003.
- Terminal escape-sequence hardening of v1.19.0 behaviour: ADR 0013.

## Evidence
- `Packages/TerminalKit/Package.swift`: `revision: "464df5207fc2432e16c9a23abe538187196daf5f"`, comment
  "Pinned to the immutable commit of tag v1.19.0".
- `Packages/TerminalKit/Package.resolved`: pins `swiftterm` at `464df52…` and `swift-argument-parser` 1.8.2 at
  `6a52f32…`.
- `Makefile`: `SWIFTTERM_REV`, `SWIFTTERM_VERSION := 1.19.0`, `OSV_QUERY_URL`, target `audit`, and
  `-skipPackagePluginValidation` in `XCODEBUILD`.
- OSV commit query for 1.0.7 → `{}`; version query flags 1.0.7 (per DECISIONS; not re-run for this ADR).
- Scaffold commit `55b072e`.

## References
- [`../DECISIONS.md#2026-10-28--swiftterm-v1190-pinned-by-commit-464df5207fc2432e16c9a23abe538187196daf5f`](../DECISIONS.md#2026-10-28--swiftterm-v1190-pinned-by-commit-464df5207fc2432e16c9a23abe538187196daf5f)
  — "SwiftTerm v1.19.0 pinned by commit …"
- [Makefile](../../Makefile), [Packages/TerminalKit/Package.swift](../../Packages/TerminalKit/Package.swift),
  [Package.resolved](../../Packages/TerminalKit/Package.resolved)
- [CLAUDE.md](../../CLAUDE.md) §2, §6; [STATE.md](../slp/STATE.md) "Prerequisites on a dev machine"
- Commit `55b072e`
