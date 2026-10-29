# 0014 — Test isolation of the hosted app
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §8: no test depends on the developer's machine state.
- App tests (`KiteTests`) run inside the hosted app. In step 7a the Lead found, fix round by fix round
  (review `07a-app-shell.md`):
  - **FR2:** the hosted test app used the real `com.kite.app` defaults domain and restored the last project.
  - **FR3:** 64 leaked `kite.tests.<UUID>.plist` files plus 1 `*.under-test.*` file in `~/Library/Preferences`, and
    a second `UserDefaults.standard`.
  - **FR4:** deleting the suite plist after use races with `cfprefsd`: 16 leftover files right after `make test`,
    24 a minute later (cfprefsd writes the emptied domain back after deletion).

## Decision
- **`KITE_UNDER_TEST=1`** is set in the scheme's test action only (`schemes.Kite.test.environmentVariables` in
  `project.yml`); a Supervisor-authorised `project.yml` change. The key lives in `App/Constants/LaunchEnvironment.swift`.
- **Under test, `AppEnvironment` does not restore the last project** and **always uses `InMemorySettingsStore`**:
  nothing under test touches the defaults on disk.
- **`UserDefaults.standard` appears only in the composition root** (`App/AppEnvironment.swift`, with a comment).
- **`UserDefaultsSettingsStore` tests use `TemporaryDefaultsSuite`**, a suite named by the absolute path
  `$TMPDIR/kite-tests-<UUID>/defaults.plist`; `remove()` deletes that directory. A late `cfprefsd` write can only
  reach the temp directory, never `~/Library/Preferences`.

## Alternatives considered
- **Hosted tests on the real `com.kite.app` domain** — rejected (FR2): touches user state, restores the last project.
- **A volatile `com.kite.app.under-test.<UUID>` suite** — rejected (FR3): its plist leaked; the in-memory store is
  stricter.
- **Named `kite.tests.<UUID>` suites, deleting the plist after use** — rejected (FR4): races with `cfprefsd`.

## Consequences
### Positive
- `make test` leaves nothing in `~/Library/Preferences`, `$TMPDIR` or the `com.kite.app` domain.
- The App's real persistence path is still tested, against an isolated plist.
### Negative
- Under test the app never exercises the real `UserDefaults.standard` store end to end.
- Hosted tests depend on the scheme variable; `AppEnvironmentIsolationTests` checks that it is set.
### Follow-ups
- None recorded.

## Evidence
- `AppEnvironmentIsolationTests` (3 tests, plus `settingsStore is InMemorySettingsStore`) and
  `TemporaryDefaultsSuiteTests` (2 tests).
- After `make generate`: `grep -n KITE_UNDER_TEST Kite.xcodeproj/xcshareddata/xcschemes/Kite.xcscheme` → line 58
  (report `07a-app-shell.md`).
- Leftover check by the Lead after the final clean `make test` (finished ≈ 08:05:00, measured 08:06:46):
  - `ls ~/Library/Preferences | grep -cE '^kite\.tests\.|\.under-test\.'` → 0
  - `ls "$TMPDIR" | grep -c kite-tests-` → 0
  - `defaults read com.kite.app | grep -cE 'kite\.tests|projects\.|layout\.'` → 0
- Clean rebuild: App 57 tests, all packages pass, lint `0/221 files require formatting` (review 07a).

## References
- [DECISIONS — Step 7a App shell accepted (recorded retroactively)](../DECISIONS.md#2026-10-29--step-7a-app-shell-accepted-recorded-retroactively)
- Brief [`07a-app-shell.md`](../slp/briefs/07a-app-shell.md) (fix rounds 2–4),
  review [`07a-app-shell.md`](../slp/reviews/07a-app-shell.md), report [`07a-app-shell.md`](../slp/reports/07a-app-shell.md)
- Commits: `4a6a2ab` (implementation), `9d83519` (merge), `a87cdff` (acceptance)
