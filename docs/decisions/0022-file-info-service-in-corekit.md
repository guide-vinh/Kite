# 0022 — File info service in CoreKit / FileSystemKit
- **Status:** Accepted
- **Date:** 2026-10-30

## Context
- CLAUDE.md §3: "Every service is defined as a **protocol in CoreKit** and implemented in its kit"; `App/` holds the
  composition root, views and view models only.
- Step 7b put the file-details service (`FileInfoProviding`, `FileManagerFileInfoProvider`) and its model and error
  (`FileInfo`, `FileInfoError`) in `App/`. Reading file attributes is disk I/O, so it is a service under §3.
  The spec traceability of 2026-10-29 listed this as step 8 item 3 (`docs/slp/STATE.md`, "Step 8 work list").
- Other protocols in `App/` were reviewed at the same time: `FolderPicking`, `FolderValidating` and the
  `SettingsStore` implementations.

## Decision
- **Moved to CoreKit (public):** `FileInfoProviding`, `FileInfo` (public memberwise init) and `FileInfoError`
  (`Packages/CoreKit/Sources/CoreKit/`). CoreKit cannot see App types, so the model and the error move with the
  protocol.
- `FileInfoError.errorDescription` is localized in CoreKit's `FileSystemErrors` table (`bundle: .module`), key
  `fileInfo.error.unreadable %@`; the English and Vietnamese text is unchanged. The old key
  `fileInfo.error.unreadable` was removed from `App/Resources/Workspace.xcstrings`.
- **Moved to FileSystemKit (public):** `FileManagerFileInfoProvider`
  (`Packages/FileSystemKit/Sources/FileSystemKit/FileManagerFileInfoProvider.swift`); its tests moved to
  `FileSystemKitTests`. `AppEnvironment` (the composition root) creates it and injects it through
  `WorkspaceServices`.
- **Stay in `App` (Supervisor decision, STATE item 3):**
  - `FolderPicking` / `OpenPanelFolderPicker` and `FolderValidating` / `FileManagerFolderValidator` are UI adapters
    of the project picker (an `NSOpenPanel` and the picker's check of the chosen folder), not shared services.
  - The `SettingsStore` protocol is already in CoreKit; its implementations (`UserDefaultsSettingsStore`,
    `InMemorySettingsStore`) stay in `App`, the composition layer that decides where settings persist.

## Alternatives considered
- **Leave the file-info service in `App`** — rejected: violates §3 (service protocol outside CoreKit).
- **Move `FolderPicking` / `FolderValidating` to CoreKit too** — rejected by the Supervisor: they are UI adapters
  used only by the app shell; no kit implements or consumes them.

## Consequences
### Positive
- Every I/O service protocol used by the workspace now lives in CoreKit; its implementation is tested in its kit.
### Negative
- CoreKit's `FileSystemErrors` table now also holds the file-details error text.
### Follow-ups
- None recorded.

## Evidence
- `make generate && make build && make test` after the move (report `docs/slp/reports/08-hardening.md`, item 3).
- Tests: `FileSystemKitTests/FileManagerFileInfoProviderTests` (3 cases, moved from `AppTests`),
  `CoreKitTests/FileInfoErrorLocalizationTests` (EN + VI text, catalog key, `~` abbreviation).

## References
- Brief [`08-hardening.md`](../slp/briefs/08-hardening.md), report [`08-hardening.md`](../slp/reports/08-hardening.md)
- `docs/slp/STATE.md` "Step 8 work list", item 3
- Related: [0019](0019-string-catalogs.md) (string catalogs per kit)
