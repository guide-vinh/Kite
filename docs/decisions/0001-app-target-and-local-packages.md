# 0001 — App target plus local Swift packages, one-way dependencies
- **Status:** Accepted
- **Date:** 2026-10-28

## Context
- CLAUDE.md §2 fixes the stack: macOS 14+, Swift 6 language mode, strict concurrency complete, XcodeGen from
  `project.yml`, feature code in local packages under `Packages/`, dependency direction `App → kits → CoreKit`.
- §2 lists `App/` next to the packages without saying whether it is a package or the app target.

## Decision
- **`App/` is the Xcode app target `Kite`, not a Swift package** (user's choice). It holds the composition root
  (`App/AppEnvironment.swift`), SwiftUI views and view models only.
- **View models are tested in the `KiteTests` target** (sources in `AppTests/`, hosted by `Kite.app`, run by
  `xcodebuild test`).
- **Five local packages:** `Packages/{CoreKit,ProcessKit,GitKit,FileSystemKit,TerminalKit}`.
  - `CoreKit` holds protocols, models, errors, `LogCategory`, `LoggerFactory`; no UI, no third-party dependency.
  - `ProcessKit`, `GitKit`, `FileSystemKit`, `TerminalKit` depend only on `CoreKit`; they talk to each other only
    through CoreKit protocols. Each kit has one log category (`<Kit>LogCategory.swift`).
  - Exception, test target only: `GitKitTests` depends on `ProcessKit` to run real git in temp repos
    (`Packages/GitKit/Package.swift`, comment "Test-only").
- **Every package:** `swift-tools-version: 6.2`, `swiftLanguageModes: [.v6]` (implies complete strict concurrency),
  `swiftSettings: [.treatAllWarnings(as: .error)]` on our targets. The remote SwiftTerm package is not affected.
- **App target settings in `project.yml`:** `SWIFT_VERSION: "6.0"`, `SWIFT_STRICT_CONCURRENCY: complete`,
  `SWIFT_TREAT_WARNINGS_AS_ERRORS: YES`, deployment target macOS 14.0.
- **Bundle id `com.kite.app`** (user's choice); test bundle `com.kite.app.tests`.
- **Tooling:** XcodeGen + SwiftFormat via Homebrew; SwiftLint is not used in Phase 1 (user's choice).
  `.xcodeproj` is generated (`make generate`), never edited by hand.

## Alternatives considered
- **`App/` as a Swift package** — not chosen; the user chose the app target (DECISIONS "Project structure"). No
  further reason recorded.
- **Kits depending on each other directly** — ruled out by CLAUDE.md §2 (only through CoreKit protocols).
- **SwiftLint** — not used in Phase 1 (user's choice); `make lint` runs `swiftformat --lint .` only.

## Consequences
### Positive
- Feature kits build and test alone with `swift test --package-path Packages/<Kit>` (`make test` loops over them).
- Warnings fail our own code at compile time, independent of the Makefile gate (ADR 0005).
- CoreKit stays free of AppKit; this drove ADR 0012 (`TerminalSession.view` as `AnyObject`).
### Negative
- View-model tests need the hosted app (`TEST_HOST`), which brought the isolation work in ADR 0014.
- `GitKitTests → ProcessKit` is a test-only cross-kit edge; it must not spread to the `GitKit` library target.
### Follow-ups
- None recorded.

## Evidence
- `project.yml`: target `Kite` (`type: application`, `sources: App`, depends on the five packages), target
  `KiteTests` (`sources: AppTests`, `TEST_HOST: $(BUILT_PRODUCTS_DIR)/Kite.app/Contents/MacOS/Kite`).
- `Packages/*/Package.swift`: all five declare `// swift-tools-version: 6.2`, `.treatAllWarnings(as: .error)` and
  `swiftLanguageModes: [.v6]`; non-Core kits list only `../CoreKit` as a library dependency.
- Supervisor verification after step 7c: clean rebuild, 377 tests pass (App 137, CoreKit 34, ProcessKit 55,
  GitKit 79, FileSystemKit 35, TerminalKit 37) (DECISIONS "Step 7c").
- Scaffold commit `55b072e` (2026-10-28).

## References
- [`../DECISIONS.md#2026-10-28--project-structure`](../DECISIONS.md#2026-10-28--project-structure) — "Project structure"
- [`../DECISIONS.md#2026-10-29--build-gates-under-gnu-make-381`](../DECISIONS.md#2026-10-29--build-gates-under-gnu-make-381)
  — "Build gates under GNU Make 3.81", Step 4 bullet (`GitKitTests` may depend on `ProcessKit`)
- [CLAUDE.md](../../CLAUDE.md) §2, §3; [STATE.md](../slp/STATE.md) "What exists now"
- [project.yml](../../project.yml), [Packages/GitKit/Package.swift](../../Packages/GitKit/Package.swift)
- Commit `55b072e`
