# 0038 — Project quick switcher: one app-wide model shown per window, in-memory activation order, ⌘⌫ guarded twice
- **Status:** Accepted (pending Supervisor review of step 31)
- **Date:** 2026-11-06

## Context
- The project rail (DECISIONS 2026-11-03) lists open projects only; recents are reached through the clock button and a
  ⌃⌘P quick switcher. The rail's spec §4 proposed ⌃⌘P as a Supervisor choice "to be checked against the step-25
  JetBrains keymap table before coding".
- Kite still has one window per project (ADR 0023). Rail step B (one host window) comes after this step, so the
  switcher must not build toward it beyond a small data seam.
- The popup card family (ADR 0027, 0034, 0035) already has the card, the field, the footer and the "cards close each
  other" rule. The step charter asks for the same family, keyboard first, and a readable missing-folder state that
  never removes a recent without a user action.
- Design: `docs/design/project-switcher/spec.md` and `tokens.md` (Fable, derived from render 05 of the rail design and
  the shipped card; the shipped card wins where they differ).

## Decision
- **Keymap check (done before coding; no clash).** ⌃⌘P is unbound in both Kite presets. WebStorm 2025.3.3's own platform
  keymaps (`lib/app.jar`: `Mac OS X 10.5+`, `Mac OS X`, `$default`, `macOS System Shortcuts`) have no `control meta P`;
  the macOS keymap uses ⌃⌘ only for R, ↑, →, ←, Space. `ShortcutAction.switchProject` is bound to ⌃⌘P in both presets
  (`ShortcutRegistry.switchProject`, a shared key), context global; the menu item is in the Window menu above the Go to
  Project items (`ProjectRailCommands`), disabled outside a project window. Side note for step B: JetBrains' Next /
  Previous Project Window are ⌥⌘` / ⌥⇧⌘`, not ⌘` as the rail spec §4 says; ⌘` stays the system's window cycling.
- **One app-wide `ProjectSwitcherViewModel`** (built in `AppEnvironment`, no I/O in init), shown by the one window that
  asked (`isPresented(in:)`); asking in another window moves the card there. The list is app-wide anyway, and one model
  means zero per-window cost and no launch cost: nothing is read until `present`.
- **Data behind `ProjectSwitcherSource`** (`App/Services/`): open projects, recents that are not open, a folder re-check
  and a removal. `ProjectSwitcherRailSource` adapts `ProjectRailViewModel` + `ProjectOpening`. This is the only seam kept
  for rail step B.
- **Pure list model.** `ProjectSwitcherList` orders and filters (Quick Open's `FuzzyMatcher`): open projects most recently
  activated first with the current project last, then recents; with a query the sections stay and the best match
  leads each. Initial selection is the first non-current row, so ⌃⌘P ↩ returns to the previous project.
- **Activation order is in memory only** (`ProjectActivationOrder`), fed by an additive `onBecameKey` hook on
  `ProjectWindowObserver` (`NSWindow.didBecomeKeyNotification`). Nothing is persisted; a closed project drops out.
- **Choosing reuses the existing paths.** An open project goes through the rail's `switchTo` (window forward at the
  source's frame); a recent through the rail's `openRecent` (validation, recents update, error to the window's banner).
  The card dismisses first, so it is gone when the user comes back. A missing folder is never opened and never removed by
  ↩, by a failed open or by the folder check.
- **Removal is explicit:** the row's context menu or ⌘⌫ with an empty query (with text, ⌘⌫ keeps its text meaning).
  ⌘⌫ is also File > Move to Trash, so it is guarded twice: `TrashCommandRouter` disables the item while the card is
  open, and the card's field claims the key in `performKeyEquivalent` (`FocusOnAppearTextField.claimsCommandDelete`),
  which AppKit asks before any menu item, routing it to the field editor as `deleteToBeginningOfLine:`.
- **The recents folder check is concurrent** (`ProjectPickerViewModel.refreshAvailability()`, a task group applying each
  result in place), so one unmounted path never delays the other rows' marks. Welcome shares it and keeps its order.
- **The project window's observer is applied to one view** (`ProjectWindowView.singleContent`): over a `WindowGroup`'s view list,
  a modifier on an `if/else` applies per branch, so the observer was rebuilt when the workspace arrived and left dead
  hooks. This also repaired double-⇧ and the quit question's window activator in real windows.
- **Cards close each other** in both directions through an additive `dismissProjectSwitcher` hook on
  `WorkspaceViewModel`, installed where `hostsWindow` is.
- **One size budget for the card family** (`PopupGeometry`, Supervisor decision after round 1): `QuickOpenCard` measures
  the window and publishes its height (`\.popupContentHeight`); lists read it, so Search Everywhere, Recent Files and the
  switcher keep field and footer inside the minimum window at every text size, and the card keeps
  `Layout.popupHorizontalWindowMargin` from the window's sides. Find in Files keeps its own size.
- **The esc cap shows once**, in the field row, as Floating Glass mock 08 does; the footers no longer list it.
- **A field editor is never remembered as the previous responder** (`FocusOnAppearTextField`): one card replacing
  another hands on what the first card remembered, so esc returns the keyboard to the real view.

## Alternatives considered
- **One switcher per window** (like Search Everywhere) — rejected: the list is app-wide, and the step budget asks for
  zero launch cost; one model with a presenting-window id does the same with less state.
- **Persisting the activation order** — rejected (charter: nothing persisted; rail order is the fallback after launch).
- **A new open path for recents** — rejected by the charter: reuse the recents path.
- **A different removal key than ⌘⌫** (not recorded in sources) — not chosen: the spec picked ⌘⌫, and the two guards
  make the Move to Trash clash safe.

## Consequences
### Positive
- No launch cost; the switcher is a pure function of the rail and the picker until it is shown.
- Rail step B can swap `ProjectSwitcherSource` without touching the card or the list model.
### Negative
- The activation order is lost on relaunch (first ⌃⌘P after launch lists rail order).
- Two guards for one key is more to keep in step; both are tested, and ran live on the build before the last edit.
### Follow-ups
- Rail step B replaces `switchTo` with an in-place workspace swap behind the same source.
- Welcome's dimmed missing-folder name (`Label` @ 0.4) is below 4.5:1 (Fable, step 31); outside this step.

## Evidence
- Lead clean gate on `26dd89c`: exit 0; App 1559 (+104), TerminalKit 732 (+1), others unchanged. Only the allow-listed warnings.
- Review: `../slp/reviews/31-project-switcher.md`. Brief: `../slp/briefs/31-project-switcher.md`. Report:
  `../slp/reports/31-project-switcher.md`.

## References
- `../DECISIONS.md#2026-11-03--user-decisions-project-rail-fast-project-switching`
- ADR 0023 (one window per project), 0027 (Quick Open card), 0034 (Search Everywhere; cards close each other),
  0036 (UI text size).
- `../design/project-switcher/spec.md`, `../design/project-switcher/tokens.md`.
