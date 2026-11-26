# Project structure
- **Date:** 2026-10-28
- **Author:** Not recorded.

- **`App/` is the Xcode app target**, not a Swift package. View models are tested in the `KiteTests`
  target (`xcodebuild test`). Feature code lives in `Packages/{CoreKit,ProcessKit,GitKit,FileSystemKit,TerminalKit}`.
  Reason: user's choice.
- **Bundle id `com.kite.app`.** Reason: user's choice.
- **Each package uses `swift-tools-version: 6.2`, `swiftLanguageModes: [.v6]` and `.treatAllWarnings(as: .error)`**
  (the Swift 6 language mode implies complete strict concurrency). Reason: warnings-as-errors applies to our code only,
  not to the remote SwiftTerm package.
- **`.gitignore` filter toggle is in Phase 1:** a protocol `IgnoreChecking` in CoreKit, implemented in GitKit with
  `git check-ignore -z --stdin`. Reason: CLAUDE.md §7; user confirmed.
- **Tooling: XcodeGen + SwiftFormat via Homebrew; SwiftLint is not used in Phase 1.** Reason: user's choice.
- ADR: [0001](../0001-app-target-and-local-packages.md)
