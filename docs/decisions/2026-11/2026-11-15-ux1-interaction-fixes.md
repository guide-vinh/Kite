# UX1 interaction fixes (audit `docs/slp/reports/UX1-interaction-audit.md`, report `docs/slp/reports/UX1-fixes.md`)
- **Date:** 2026-11-15
- **Author:** Not recorded.

Budget for every click: about 100 ms to a visible result, no click eaten, no focus stolen or lost.
- **Supervisor decisions.**
  - UX1-17: after a successful commit, the keyboard goes back to the responder the commit field took it from (usually
    the terminal; else the focus fallback). A failed commit keeps the field focused.
  - UX1-19: the Find in Files debounce is 150 ms (`Timing`), and "Searching…" shows as soon as the query changes.
  - UX1-12: `acceptsFirstMouse` only on chrome that is clicked when coming back from another app: terminal pills, "+",
    the rail, tree rows and Changes rows. Never on the terminal or the editor text, where a first click must not type,
    place a caret or select.
  - UX1-14: fix only if a test shows the delay; otherwise it goes to the live check.
  - UX1-15: a tooltip that only repeats text shown in full is dropped. A tooltip stays when the text is truncated, or
    when it adds information (for example a path); icon-only buttons keep theirs.
- **Lead decisions.**
  - UX1-01: measured first. The `.id` rebuild of a project switch took about 162 ms in a hosted Debug window. Each
    claimed project's content is now kept alive in its own `NSHostingView` (`ProjectSlotHost`), with AppKit `isHidden`
    on every project except the shown one. A hidden project therefore has no hit testing, cursor rects, tracking areas
    or tooltips. The switch takes 88.8 ms (median, hosted Debug); an opacity-only version took 112 ms. Two extra kept
    projects cost about 23 MB resident. Scroll, selection and split sizes survive a switch.
  - UX1-02: each workspace records its focus owner (editor, Files, Changes, commit field or terminal) and restores it
    after a switch; when that owner is gone, `focusFallback()` is used instead.
  - UX1-03: one focus fallback (`ToolWindowsViewModel.focusFallback()`): the editor if it has a tab, else the terminal
    if shown, else the shown sidebar tool window. It is used by hide, Esc and maximize restore.
  - UX1-18: a tool-window key, ⌘T or Maximize pressed during a branch switch or stash is queued, and the last one runs
    when git ends. It is dropped if git ends on a card the user must read.
  - UX1-05: the anchored branch popup and Command History let an outside click through: the card closes and the click
    reaches the view under it. Centred, dimmed cards stay modal. UX1-06: a scrim is inert from the moment its card is
    dismissed. A dismissed card's late field never takes the keyboard (a real race, found through a flaky test).
  - UX1-11: the editor Info card is shown in a non-activating child panel (the 0db39ed pattern). It is an opaque card
    with no arrow; the editor keeps the keyboard, and a click elsewhere both closes the card and places the caret.
  - UX1-07/08: the Chrome rule. While the pointer is in a tab strip, widths stay fixed per slot; after a close or a
    stage, hover is rechecked from the real mouse location. A "+" clicked twice still moves by the new pill's width,
    as in Chrome.
  - UX1-09: stage or unstage of one plain row moves the row before git runs; a failure moves it back. Multi-row,
    conflicted and discard operations still read the status first.
  - UX1-10: New AI Session opens its tab at once and holds the command until the tool check answers. If the tool is
    not found, nothing is typed. The probe's answer is cached per tool and environment.
  - UX1-12, as built: SwiftUI's `allowsWindowActivationEvents`, behind `.takesFirstClick()`, on the pills, "+", the
    rail, tree rows and Changes rows; the terminal and the editor are untouched. An AppKit wrapper was rejected because
    the window hit-tests SwiftUI's own row cells, so a wrapper would have to take the rows' clicks, drags and menus.
    The API exists on macOS 15 and later only; on macOS 14 these views keep activate-only (the old behaviour).
  - UX1-14: no delay was found. A single click selects in about 42 ms on the tree and on Changes, against a 500 ms
    double-click interval. Nothing was changed; the test stays as a guard, and the live check repeats the measurement.
