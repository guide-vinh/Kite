# Known non-diagnostic build output → resolved 2026-10-29
- **Date:** 2026-10-28
- **Author:** Not recorded.

- **Two "warning:" lines do not come from our code and cannot be turned off by a build setting.** Exact text:
  - Xcode's `appintentsmetadataprocessor`: `warning: Metadata extraction skipped, no AppIntents.framework dependency found`
  - SwiftPM, while packaging SwiftTerm's resource bundle: `warning: missing creator for mutated node: ('…/SwiftTerm_SwiftTerm.bundle/Contents/MacOS')`
- **Decision (Supervisor, under the authority delegated on 2026-10-29): approved exceptions, matched exactly** in
  `scripts/allowed-warnings.txt`.
- **The rule is enforced more strictly than before:** `make build` and `make test` now fail on *any* other `warning:`
  line (`scripts/check-warnings.sh`, with `pipefail`). Verified with an injected compiler warning, and with the same
  "missing creator" warning for a different bundle; both were rejected (exit 1).
  **Superseded in part:** the `.SHELLFLAGS` pipefail never worked under GNU Make 3.81. See "Build gates under GNU
  Make 3.81" and ADR [0008](../0008-build-failure-propagation-make-381.md).
- ADR: [0005](../0005-zero-warning-gate.md)
