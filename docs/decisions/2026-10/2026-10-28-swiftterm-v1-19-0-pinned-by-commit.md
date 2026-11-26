# SwiftTerm v1.19.0 pinned by commit `464df5207fc2432e16c9a23abe538187196daf5f`
- **Date:** 2026-10-28
- **Author:** Not recorded.

- **Why v1.19.0:** it is the latest stable 1.x release (2026-08-18) and it includes the 1.18.0 fix for
  "dropped child-exit event for fast-exiting processes". The newer tags were rejected:
  - v1.20.0 is flagged as a *prerelease* ("one last release before we land the breaking changes").
  - v1.99.x is a 2.0 preview that changes APIs.
- **API we rely on, checked in the v1.19.0 source:**
  - `LocalProcessTerminalView.startProcess(executable:args:environment:execName:currentDirectory:)`
  - `LocalProcessTerminalViewDelegate.processTerminated(source:exitCode:)`
- **Why pin by commit SHA instead of `exact:` version:** a tag can be moved to other code; a commit SHA cannot.
- **Known vulnerabilities:** CVE-2022-23465 / GHSA-jq43-q8mx-r7mq (title-reporting escape → command injection) was
  fixed in 1.2.0, so it does not affect 1.19.0. OSV returns no advisories for 1.19.0. `make audit` re-checks two things:
  1. the tag still points to the pinned SHA;
  2. OSV advisories for the version.

  OSV does not index SwiftTerm *by commit*: a commit query for the vulnerable 1.0.7 returned `{}`. The audit
  therefore queries by package and version, which was verified to flag 1.0.7.
- **Transitive dependencies:**
  - `swift-argument-parser` 1.8.2 (`6a52f32…`) is resolved, because SwiftTerm's own CLI/sample targets declare it. It is
    not linked into Kite.
  - `swift-docc-plugin` is declared but SwiftPM did not resolve it.
  - SwiftTerm runs one build-tool plugin, `SwiftTermBuildInfoPlugin`. It was reviewed at this commit: it only runs
    read-only `git` commands inside the SwiftTerm checkout and writes a Swift file with branch/tag/commit strings.
    No network access, nothing read outside that checkout. Builds therefore pass `-skipPackagePluginValidation`.
  - Approved by the user on 2026-10-28.
- **Lock enforcement:**
  - Xcode 27 does not write a project-level `Package.resolved` for this project. Tried with a metadata directory,
    with a direct project-level declaration and with an empty package cache; none of them produced one. So
    `-onlyUsePackageVersionsFromResolvedFile` would enforce nothing.
  - Instead, `make verify-pins` (run before every `build`/`test`) compares Xcode's checkout (`workspace-state.json`)
    with the committed `Packages/TerminalKit/Package.resolved`. A different revision or an unexpected package fails
    the build; this was verified with a tampered lockfile.
  - Dependency updates only happen through `make resolve`; review the lockfile diff before committing.
- **Prerequisite:** SwiftTerm compiles a Metal shader, so Xcode's *Metal Toolchain* component must be installed:
  `xcodebuild -downloadComponent MetalToolchain` (Apple component, about 840 MB).
- ADR: [0002](../0002-swiftterm-pinned-by-commit.md), [0003](../0003-lock-enforcement-verify-pins.md), [0013](../0013-terminal-escape-sequence-security.md)
