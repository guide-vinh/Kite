# 0012 — `TerminalSession.view` as `AnyObject`
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §2: CoreKit holds shared protocols and has **no UI**.
- The plan's target protocol in `docs/slp/STATE.md` ("Target CoreKit protocols") declares
  `var view: NSView { get }` on `TerminalSession`, which would make CoreKit import AppKit.
- The terminal view itself is SwiftTerm's `LocalProcessTerminalView`, created in TerminalKit and hosted by the App.

## Decision
- **`TerminalSession.view` is `AnyObject`**, documented as the platform `NSView`
  (`Packages/CoreKit/Sources/CoreKit/TerminalSession.swift`). AppKit stays in TerminalKit and App.
- A TerminalKit test asserts `session.view is NSView`.
- The App (step 7c) casts with `as? NSView` (never `as!`); a failed cast gives the typed
  `TerminalPanelError.unsupportedView`, and the session is not started (`App/Models/TerminalPanelError.swift`,
  `TerminalHostView`).

## Alternatives considered
- **`var view: NSView` in CoreKit** (the STATE target protocol) — rejected: it breaks "CoreKit — no UI" (§2).
- **Force cast `as! NSView` in the App** — rejected: forbidden by CLAUDE.md §6.

## Consequences
### Positive
- CoreKit has no AppKit or SwiftUI import.
- A wrong view type surfaces as a readable error instead of a crash.
### Negative
- The type system no longer guarantees an `NSView`; correctness relies on the TerminalKit test and the checked cast.
### Follow-ups
- None recorded.

## Evidence
- Review `06-terminalkit.md`, "Checked and fine": `TerminalSession.view: AnyObject` documented as an `NSView`; a test
  asserts `session.view is NSView`. TerminalKit 37 tests, 3 runs, no flakes.
- Review `07c-terminal-ui.md`: `as? NSView` with typed `TerminalPanelError.unsupportedView`.

## References
- [DECISIONS — Step 6 TerminalKit accepted](../DECISIONS.md#2026-10-29--step-6-terminalkit-accepted)
- [`docs/slp/STATE.md`](../slp/STATE.md) ("Target CoreKit protocols"; "7c, terminal")
- Brief [`06-terminalkit.md`](../slp/briefs/06-terminalkit.md) (design choice "CoreKit stays UI-free"),
  review [`06-terminalkit.md`](../slp/reviews/06-terminalkit.md), review [`07c-terminal-ui.md`](../slp/reviews/07c-terminal-ui.md)
- Commits: `0e5da44` / `93bd139` (step 6), `9212ffb` / `3471b3a` (step 7c)
