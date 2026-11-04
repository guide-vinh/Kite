# 0034 — Search Everywhere: one card with tabs, double-⇧ through the app's one event monitor; the Find in Files popup
- **Status:** Accepted (pending Supervisor review of step 25 round C)
- **Date:** 2026-11-05
- **Revised:** 2026-11-05, step 25 round C2: the Find in Files popup and Search Everywhere's hand-off to it.

## Context
- Phase 2 asks for IntelliJ's Search Everywhere (`../DECISIONS.md`, 2026-11-02; brief
  `../slp/briefs/25-keymap-search-everywhere.md`, round C): double-⇧ opens one field with the tabs All / Files /
  Actions / Settings; Go to File (⇧⌘O / ⌘P) and Find Action (⇧⌘A / ⇧⌘P) open it on Files / Actions.
- Quick Open (ADR 0027) already has the card, the index and the fuzzy matcher; Recent Files and Go to Line reuse its
  card (round A2).
- Shift tapped twice has no key: AppKit sends only `flagsChanged` events for a modifier, and menus match key
  equivalents of key-down events. No `NSMenuItem` and no SwiftUI `.keyboardShortcut` can express it.

## Decision
- **One card.** `SearchEverywhereViewModel` (one per project window) drives the Quick Open card (`QuickOpenCard`,
  `QuickOpenField`, the scrim). Quick Open becomes its Files tab: the window's `QuickOpenViewModel` keeps the index,
  the async search and the rows, and Search Everywhere sets its query. Recent Files and Go to Line keep their own
  cards. An empty Files query lists the open tabs most recently used first.
- **Tabs switch with Tab / ⇧Tab** (IntelliJ), wrapping; ⌘→ / ⌘← stay the field's own caret keys. `>` first switches
  to Actions; `name:N(:C)` opens the chosen file at that line (A2's go-to-line path).
- **Actions are the real main menu,** read when the card opens (each menu updated first, as AppKit does before showing
  it), as values (`MenuActionEntry`: title path, key text, enabled). Skipped: separators, submenu parents, hidden
  items, the hidden aliases (also by identifier), custom-view items, Services, the window list and Search
  Everywhere's own items (by title: SwiftUI's items carry no identifier of ours). Running an entry finds its item
  again by title path — SwiftUI replaces items when it updates a menu — and performs it through its menu, after the
  card closed and gave the keyboard back, so it acts on the window that was key. Recently run actions are kept in
  memory for the app run.
- **Settings** are a catalog (`SettingsControl`: tab, label from the Settings table, EN/VI keywords). Choosing one sets
  the app's `SettingsNavigationViewModel` (which `SettingsView` shows) and opens the Settings window
  (`openSettings`); the marked control takes focus.
- **Double-⇧ is the app's one event monitor (the exception).** `DoubleShiftMonitor` installs one local monitor
  (`NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown])`) through `EventMonitorInstalling`, feeds
  every event to the pure `DoubleShiftDetector` (injected clock, `Timing.doubleShiftInterval`) and **always returns the
  event unchanged**: it observes, it never swallows or alters a key, so the terminal and the editor see exactly what
  they saw before. A local monitor sees events before any view, so double-⇧ also works with the terminal focused.
  `SearchEverywhereOpener` opens the card only in the key project window, never while an app-modal window runs or
  the key window has a sheet. Installed once by `KiteApp` when the first window appears (building `AppEnvironment`
  installs nothing), removed in `applicationWillTerminate`. No other event monitor exists in the app.

## Find in Files popup (step 25 round C2)
- **Context.** The user found the sidebar's Search segment too cramped and asked for search in its own popup (brief
  round C2).
- **One popup per project window.** `FindInFilesPopupViewModel` (built by `WorkspaceViewModel` from the injected
  `WorkspaceServices`, like every per-window model) holds whether it is shown, the window's `FindInFilesViewModel`
  (unchanged in behaviour; selection state added) and a `FindPreviewViewModel` that reads through the editor's
  `TextFileServicing` with the editor's limits and never reads a file the search would not read. Because the search
  model lives as long as the window, the query, options and globs are there again at the next opening (in memory).
- **Look.** `FindInFilesPopup` reuses Quick Open's card chrome (`QuickOpenCard` with a fixed size: scrim, card
  background, hairline, shadow), centred at `Layout` fractions of the window with a minimum: query and toggles, globs,
  grouped results, and a preview of whole lines in the theme's syntax colours. `ProjectWindowContent` shows it over
  everything; it and the other cards close each other.
- **Entry points.** Edit → Find in Files… (⇧⌘F), View → Tool Windows → Search (⌘3, ADR 0033 revision) and Search
  Everywhere's last All row, "Find in Files: <query>", shown for a query that is not blank (also under "No matches").
  Running that row closes Search Everywhere first (keyboard given back), then opens the popup with the query.
- **Keyboard back on close.** The popup's field is a SwiftUI `TextField`; an invisible AppKit anchor behind the card
  (`FocusRestoringAnchor`) remembers the window's first responder when it joins the window (a field editor is never
  remembered) and makes it first responder again when the popup closes (Esc, a click outside, Return). Search
  Everywhere's field does the same with `FocusOnAppearTextField`.
- **Alternatives.** Keeping the sidebar segment beside the popup (two Find in Files UIs); a separate `NSPanel` (a
  second window outside the project window's focus chain and appearance); building the preview in the view (no
  injection, untestable).

## Alternatives considered
- **A menu item with a key equivalent:** impossible for a double tap (see Context).
- **A global monitor / event tap:** sees other apps' keys and needs Accessibility permission; a local monitor sees only
  Kite's events.
- **`flagsChanged` overrides in views:** every focusable view (terminal, editor, lists, fields) would need it, and the
  terminal's SwiftTerm view is third-party.
- **Two cards (Quick Open and Search Everywhere):** two looks and two code paths for the same files search.
- **Holding `NSMenuItem`s in the action rows:** they go stale when SwiftUI rebuilds a menu (round A1-1 finding).

## Consequences
- Every Shift and key-down passes through the detector (a few comparisons per event).
- Disabled menu items are listed dimmed: the list shows what the menu would show for the key window at that moment.
- Not verified live: real Shift presses, the Settings window opening on a control, actions on a real key window, the
  Find in Files popup's keys typed in a real window.
