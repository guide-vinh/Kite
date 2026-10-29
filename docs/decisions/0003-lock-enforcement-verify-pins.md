# 0003 — Lock enforcement with `verify-pins`
- **Status:** Accepted
- **Date:** 2026-10-28

## Context
- SwiftTerm is pinned by commit (ADR 0002), but its transitive dependencies are resolved by SwiftPM/Xcode. The
  build must not silently pick up a different revision.
- Xcode 27 does not write a project-level `Package.resolved` for this project. All remote dependencies are
  transitive through local packages. Three attempts produced none:
  1. with a metadata directory;
  2. with a direct project-level declaration;
  3. with an empty package cache.
- So `-onlyUsePackageVersionsFromResolvedFile` would enforce nothing.

## Decision
- **The lockfile is `Packages/TerminalKit/Package.resolved`**, the only kit with remote dependencies. It is committed.
- **`make verify-pins` runs before every `build` and `test`:**
  1. `xcodebuild … -resolvePackageDependencies` into `build/SourcePackages`;
  2. `python3 -I scripts/verify-pins.py build/SourcePackages/workspace-state.json Packages/TerminalKit/Package.resolved`.
- `scripts/verify-pins.py` compares the set of remote packages and the revision of each. A different revision, a
  missing package or an unexpected package fails.
- `xcodebuild` runs with `-disableAutomaticPackageResolution`; package tests run with
  `swift test --only-use-versions-from-resolved-file`.
- **Dependencies change only through `make resolve`** (`swift package --package-path Packages/TerminalKit update`).
  Review the lockfile diff before committing.

## Alternatives considered
- **`-onlyUsePackageVersionsFromResolvedFile` with a project-level `Package.resolved`** — rejected: Xcode 27 writes
  no such file for this project (3 attempts), so the flag would enforce nothing.

## Consequences
### Positive
- Any drift between Xcode's checkout and the committed lockfile fails `make build` / `make test`.
- Dependency updates are an explicit, reviewable step, never a side effect of a build.
- `verify-pins` is not piped, so its failure propagated even under make 3.81 (review `fix-make-gates.md`).
### Negative
- `verify-pins` runs a package resolution before every build/test (extra time; not measured in sources).
- The check relies on the private layout of Xcode's `workspace-state.json` (`object.dependencies[].packageRef`,
  `state.checkoutState.revision`); an Xcode update could change it.
### Follow-ups
- None recorded.

## Evidence
- Verified with a tampered lockfile: the build failed (per DECISIONS; not re-run for this ADR).
- `verify-pins.py` exits 1 on a missing file (confirmed by the Lead in review `fix-make-gates.md`).
- [Makefile](../../Makefile) targets `verify-pins`, `build: verify-pins`, `test: verify-pins`, `resolve`.
- Scaffold commit `55b072e`.

## References
- [`../DECISIONS.md#2026-10-28--swiftterm-v1190-pinned-by-commit-464df5207fc2432e16c9a23abe538187196daf5f`](../DECISIONS.md#2026-10-28--swiftterm-v1190-pinned-by-commit-464df5207fc2432e16c9a23abe538187196daf5f)
  — "SwiftTerm v1.19.0 …", bullet "Lock enforcement"
- [scripts/verify-pins.py](../../scripts/verify-pins.py), [Package.resolved](../../Packages/TerminalKit/Package.resolved)
- [Review fix-make-gates](../slp/reviews/fix-make-gates.md)
- ADR [0002](0002-swiftterm-pinned-by-commit.md); commit `55b072e`
