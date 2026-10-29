# 0019 — String catalogs per kit and per step
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §4: all user-facing text goes through a String Catalog (`Localizable.xcstrings`) via `String(localized:)`
  / `LocalizedStringKey`, in English and Vietnamese. §6: errors surface to the UI with a readable message.
- Typed errors live in CoreKit (CLAUDE.md §2–§3), so their messages must be localized inside a package, not only in
  the app bundle.
- Steps 7b and 7c ran in parallel and both added UI strings; one shared catalog would have produced merge conflicts
  (STATE "7b and 7c, shared integration contract").

## Decision
- **Package errors are localized in CoreKit's own resource bundle:**
  - `Packages/CoreKit/Package.swift` has `defaultLocalization: "en"` (line 8) and
    `resources: [.process("Resources")]` (line 16), added in step 2 (brief/report `02-processkit.md`).
  - One table per error family in `Packages/CoreKit/Sources/CoreKit/Resources/`: `Localizable.xcstrings`
    (`ProcessError`, step 2), `GitErrors.xcstrings` (step 3), `FileSystemErrors.xcstrings` (step 5),
    `TerminalErrors.xcstrings` (step 6).
  - Messages use `String(localized: …, table: "<Table>", bundle: .module)` (e.g. `GitError.swift:27`,
    `FileSystemError.swift:38`, `TerminalError.swift:18-19`, `ProcessError.swift:17`).
  - The other kits (ProcessKit, GitKit, FileSystemKit, TerminalKit) declare no resources and ship no catalog; every
    `LocalizedError` they throw is a CoreKit type.
- **App strings, one table per step** in `App/Resources/`:
  - `Localizable.xcstrings` (default table; 7a, e.g. `ProjectOpenError.swift:13`);
  - `Workspace.xcstrings` (`table: "Workspace"` / `tableName: "Workspace"`, step 7b);
  - `Terminal.xcstrings` (`table: "Terminal"` / `tableName: "Terminal"`, step 7c).
  - No other `table:` / `tableName:` values exist in `App/` (grep).
- **Languages:** EN + VI; `project.yml` sets `developmentLanguage: en` (line 6) and `CFBundleLocalizations: [en, vi]`
  (line 52).
- **Tests check completeness:**
  - App: `AppTests/LocalizationTests.swift` (default table: VI has every EN key; the project-open error strings
    differ from their keys),
    `AppTests/WorkspaceLocalizationTests.swift`, `AppTests/TerminalLocalizationTests.swift`.
  - CoreKit: `GitErrorLocalizationTests.swift`, `FileSystemErrorLocalizationTests.swift`, `TerminalErrorTests.swift`,
    `ProcessErrorTests.swift`; they load the `en.lproj` / `vi.lproj` sub-bundles of `Bundle.module`, so they do not
    depend on the machine's locale (briefs `03-gitkit-parser.md`, `05-filesystemkit.md`).
- **Tooling rule:** after merging new `.xcstrings`, clear `Packages/*/.build`; stale resource bundles produced false
  failures (STATE "Tooling notes"). Reviews 04–07c rebuilt with `rm -rf Packages/*/.build build/DerivedData`.

## Alternatives considered
- **One shared App catalog for 7b and 7c** — rejected by the integration contract: "Each step uses its own string
  table" (STATE; DECISIONS "Step 7a").
- **A catalog in each kit next to its code** (not recorded in sources) — not used; errors are CoreKit types, so the
  catalogs live in CoreKit.

## Consequences
### Positive
- Parallel steps did not edit the same catalog.
- Error messages are localized wherever a CoreKit error is shown, independent of the app bundle.
- Missing VI translations fail a test.
### Negative
- Keys are spread over 7 catalogs (4 in CoreKit, 3 in App).
- Unused keys stay until cleaned: 7b left `workspace.sidebar.*` in `Localizable.xcstrings` (review `07b-tree-git.md`).
### Follow-ups
- Step 8: remove the unused `workspace.sidebar.*` keys (DECISIONS "Step 7b").

## Evidence
- `find App Packages -name '*.xcstrings'` (excluding `.build`) → the 7 files above.
- `grep -rhoE 'table(Name)?: "[A-Za-z]+"' App` → only `Terminal` and `Workspace`.
- Reviews: `02-processkit.md` (ProcessError EN + VI, `vi.lproj` differs), `03-gitkit-parser.md` (`GitErrors.xcstrings`),
  `05-filesystemkit.md` (`FileSystemErrors.xcstrings`, tests load `en`/`vi` lproj bundles), `06-terminalkit.md`
  (`TerminalErrors.xcstrings`, all entries `translated`), `07c-terminal-ui.md` (`Terminal.xcstrings`, vi-has-every-en-key
  test).

## References
- [DECISIONS — Step 7a App shell accepted (recorded retroactively)](../DECISIONS.md#2026-10-29--step-7a-app-shell-accepted-recorded-retroactively)
- [DECISIONS — Step 7b file tree + git panel accepted](../DECISIONS.md#2026-10-29--step-7b-file-tree--git-panel-accepted)
- STATE ("Requirements carried to later steps", "Tooling notes"): [`STATE.md`](../slp/STATE.md)
- Briefs [`02-processkit.md`](../slp/briefs/02-processkit.md), [`03-gitkit-parser.md`](../slp/briefs/03-gitkit-parser.md),
  [`05-filesystemkit.md`](../slp/briefs/05-filesystemkit.md), [`06-terminalkit.md`](../slp/briefs/06-terminalkit.md)
- Commits: `5202d54` (step 2), `4a6a2ab` (7a), `2bd5d50` (7b), `9212ffb` (7c terminal panel)
