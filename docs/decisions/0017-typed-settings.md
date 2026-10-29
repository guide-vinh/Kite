# 0017 — Typed Settings with one source of defaults
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §4 requires one typed `Settings` model with typed keys (no raw string keys scattered around), persisted
  via `UserDefaults`, with default values defined in one place. §3 forbids singletons and global mutable state.
- Step 7a (app shell) introduced persisted state: recent projects, last project, pane sizes, file-tree toggles,
  terminal font (brief and review `07a-app-shell.md`).
- Hosted app tests leaked plists into `~/Library/Preferences` until the store was isolated under test (see
  [0014](0014-hosted-app-test-isolation.md)).

## Decision
- **CoreKit protocol plus key type:**
  - `SettingsKey<Value: Codable & Sendable>` holds a stable storage `name` and a `defaultValue`
    (`Packages/CoreKit/Sources/CoreKit/SettingsKey.swift:2`).
  - `SettingsStore` has `value(for:)` and `set(_:for:)`; reads never fail, a missing or undecodable value yields
    `key.defaultValue` (`Packages/CoreKit/Sources/CoreKit/SettingsStore.swift:1-8`).
- **All keys and defaults in one place:** `enum AppSettings` (`App/Settings/AppSettings.swift:7`), named so it does not
  shadow SwiftUI's `Settings` scene. Keys: `projects.recent`, `projects.lastOpened`, `layout.sidebarWidth`,
  `layout.bottomPanelHeight`, `fileTree.showHiddenFiles`, `fileTree.respectGitignore`, `terminal.fontName`
  (default `nil` = system monospaced font), `terminal.fontSize`. Numeric defaults come from `Layout`
  (`sidebarDefaultWidth`, `bottomPanelDefaultHeight`, `terminalDefaultFontSize`).
- **Two implementations in `App/Settings/`:**
  - `UserDefaultsSettingsStore` stores each value JSON-encoded as `Data` under `key.name`; logs only key names
    (`UserDefaultsSettingsStore.swift:5-13`). It is `@unchecked Sendable`, justified in its doc comment.
  - `InMemorySettingsStore` keeps values in memory only; it is the store whenever `KITE_UNDER_TEST=1`
    (`InMemorySettingsStore.swift:5-9`, `AppEnvironment.swift:27-28, 67-71`).
- **`UserDefaults.standard` appears only in the composition root:** `App/AppEnvironment.swift:74`, with a comment
  (lines 72-73). Everything else receives the injected `SettingsStore`.
- **Pane sizes go through Settings, not `NSSplitView.autosaveName`** (brief `07a-app-shell.md`; report: "There is no
  `autosaveName`"). `WorkspaceLayoutViewModel` reads and clamps the stored sizes on load
  (`WorkspaceLayoutViewModel.swift:19-23`).
- **Debounced layout saves:** the view model saves after `Timing.layoutSaveDebounce` (500 ms,
  `App/Constants/Timing.swift:4`) of idle time, injected in `AppEnvironment.swift:38`; `saveNow()` writes at once
  (`WorkspaceLayoutViewModel.swift:44, 50`). `saveNow()` runs when the workspace disappears
  (`WorkspaceView.swift:20-21` → `WorkspaceViewModel.saveLayout()`) and on `NSApplication.willTerminateNotification`
  (`WorkspaceView.swift:26-27` → `WorkspaceViewModel.close()`, which calls `saveLayout()`, lines 121-129).

## Alternatives considered
- **`NSSplitView.autosaveName` for pane sizes** — rejected; STATE and the 7a brief required sizes through the view
  model and persisted settings ("No `autosaveName` (STATE.md)").
- **A volatile `UserDefaults` suite under test** — rejected; the 7a review records that the in-memory store "is
  stricter than a volatile suite" (details in [0014](0014-hosted-app-test-isolation.md)).
- **Naming the namespace `Settings`** — rejected because it would shadow SwiftUI's `Settings` scene
  (`AppSettings.swift:6`; review `07a-app-shell.md` "The settings namespace is `AppSettings`").

## Consequences
### Positive
- Each key is typed; its default exists only in `AppSettings`.
- Tests and the hosted app never touch the user's defaults when `KITE_UNDER_TEST=1`.
- Divider drags do not write to disk on every move.
### Negative
- Changing a key `name` orphans the stored value (`SettingsKey.swift:3`).
- `UserDefaultsSettingsStore` needs `@unchecked Sendable` (`UserDefaults` is not annotated `Sendable` in this SDK).
- A failed encode/decode is logged, not shown to the user (`SettingsStore.swift:4`).
### Follow-ups
- Pane sizes after relaunch are still to be checked by the user (STATE "Pending with the user").

## Evidence
- Code locations above (grep of `SettingsKey`, `SettingsStore`, `AppSettings`, `UserDefaults.standard`,
  `autosaveName`, `layoutSaveDebounce` in `App` and `Packages/*/Sources`; `autosaveName` has no hit in code).
- Forbidden-pattern grep in 7c: the only hit is the justified line
  `App/AppEnvironment.swift:74: return UserDefaultsSettingsStore(defaults: UserDefaults.standard, logger: logger)`
  (report `07c-terminal-ui.md`; DECISIONS "Step 7c").
- Tests: `AppTests/WorkspaceLayoutViewModelTests.swift`, `AppTests/UserDefaultsSettingsStoreTests.swift`,
  `AppTests/AppEnvironmentIsolationTests.swift`, `Packages/CoreKit/Tests/CoreKitTests/SettingsKeyTests.swift`.
- Leftover check after the final 7a `make test`: 0 leaked suites, `defaults read com.kite.app` shows no
  `projects.`/`layout.` keys (review `07a-app-shell.md`).

## References
- [DECISIONS — Step 7a App shell accepted (recorded retroactively)](../DECISIONS.md#2026-10-29--step-7a-app-shell-accepted-recorded-retroactively)
- Brief [`07a-app-shell.md`](../slp/briefs/07a-app-shell.md), review [`07a-app-shell.md`](../slp/reviews/07a-app-shell.md),
  report [`07a-app-shell.md`](../slp/reports/07a-app-shell.md)
- Commits: `4a6a2ab` (7a implementation)
- Related: [0014](0014-hosted-app-test-isolation.md)
