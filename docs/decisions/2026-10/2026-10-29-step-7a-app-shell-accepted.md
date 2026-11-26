# Step 7a App shell accepted (recorded retroactively)
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **Design choices accepted by the Supervisor** (review `07a-app-shell.md`):
  - `FolderPicking` and `FolderValidating` stay in `App/`, because they are UI adapters.
  - Missing recent projects are marked, not pruned, and can be removed or cleared.
  - The settings namespace is `AppSettings`.
  - A single `Window` scene; opening a folder replaces the workspace.
  - The last project is restored on launch silently.
  - Layout saves are debounced by `Timing.layoutSaveDebounce`, with a save on quit or disappear.
  - `terminalFontName` defaults to `nil`, meaning the system monospaced font.
- **Hosted tests are isolated from the user's defaults** (§8):
  - the scheme test action sets `KITE_UNDER_TEST=1` (Supervisor-authorised `project.yml` change);
  - under test the last project is not restored and the store is always `InMemorySettingsStore`;
  - `UserDefaultsSettingsStore` tests use `TemporaryDefaultsSuite` (`$TMPDIR/kite-tests-<UUID>/defaults.plist`).
  - Reason: 64 + 1 leaked plists in `~/Library/Preferences`, then a `cfprefsd` race when deleting them.
- **`UserDefaults.standard` is used only in the composition root** (`App/AppEnvironment.swift`, with a comment).
- **7b/7c integration contract** (STATE):
  - `App/Services/ShellEnvironmentLoader.swift` is owned by 7b, with a fixed signature; `AppEnvironment` creates it
    once and calls `load()` at startup.
  - Each step uses its own string table: 7b `Workspace.xcstrings`, 7c `Terminal.xcstrings`.
  - The Lead that finishes second merges main and resolves the conflicts.
- **⌘W clashes with the system Close Window item;** handed to 7c (resolved there).
- **Pending with the user** (the screen was locked): the visual light/dark check, pane sizes after relaunch, the
  real Open Folder… panel flow.
- ADR: [0014](../0014-hosted-app-test-isolation.md), [0017](../0017-typed-settings.md), [0018](../0018-terminal-session-lifecycle.md), [0019](../0019-string-catalogs.md)
