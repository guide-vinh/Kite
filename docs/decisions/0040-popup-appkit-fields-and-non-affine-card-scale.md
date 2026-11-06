# 0040 — Find in Files popup: AppKit fields with an explicit height, and a non-affine card scale
- **Status:** Accepted (pending Supervisor review of step 30)
- **Date:** 2026-11-07
- **Number:** 0037 and 0039 are free on this branch but are taken on a branch still open (anchored popup card, diff
  tabs), so this ADR takes the next number free on both.

## Context
- Step 30 needs the same screen to give the same pixels. Two causes were left after fix round 1.
- **Cause D:** in about 1 of 40 openings, all three text fields of the popup ended at one height, 16 or 20, instead of
  20 for the query and 16 for the globs. Fonts and AppKit's own measures were right during an event, so one field's
  size reached another inside SwiftUI's layout of `TextField`. It persisted until the popup closed, and no variation
  of the view tree removed it. Root cause inside SwiftUI not proven.
- **Causes B and C:** `.scaleEffect` is affine, and SwiftUI hands an affine scale to AppKit-backed views as their own
  geometry. They measure at size / scale while it runs; a list's clip keeps a sub-pixel origin, and `scrollTo` at
  settle jumps past the first group.

## Decision
- **`FindPopupTextField`, an `NSTextField` in `NSViewRepresentable`,** replaces the three SwiftUI `TextField`s.
  `sizeThatFits` returns the height from `Layout.findPopupQueryTextHeight` / `findPopupGlobTextHeight` and the scale, so
  the height no longer goes through SwiftUI's text field layout. The heights are a table per text size
  (`FindPopupFieldTextHeight`), not a `ScalableLength`: a font's line height does not scale with the factor.
- **The query has its own field editor** (`FindPopupFieldEditor`, through `FindPopupFieldCell`), which sees a key before
  the text system. The field's commands, as in `QuickOpenField`, cannot do this job: ↩ and ⇧↩ are both `insertNewline:`,
  ⌥↑ is two commands, and `.onKeyPress` took these keys with any modifiers. While text is composed, every key goes to
  the input method. The keypad's Enter still arrives as `insertNewline:` and searches, as `.onSubmit` did.
- **The field takes the keyboard just after it joined the window,** not on joining: `FocusRestoringAnchorView` joins in
  the same pass and must see the responder the keyboard is taken from. `FocusOnAppearTextField` focuses on joining, so
  it is not reused.
- **`updateNSView` writes no text during marked text,** which would end the composition.
- **`PopupCardScaleEffect`:** the card scales through a `GeometryEffect` whose `ProjectionTransform` has `m14 = 1e-9`, so
  it is not affine and SwiftUI applies it to the layer. `PopupScrollOriginSnap` is gone; `PopupSettledMarker` gives the
  render harness the card's real completion.
- **All popup lists** (`FindResultsList`, `SearchEverywhereResults`, `QuickOpenResults`, `ProjectSwitcherResults`) scroll
  through `popupSelectionScroll`: only after the card settled, and on settle only if the selection changed meanwhile.

## Consequences
- `m14` relies on how SwiftUI treats a projection, which is not API. `aScaledCardLeavesItsAppKitViewsAtTheirOwnSize` and
  `aSelectionThatFitsLeavesTheListAtRest` fail if a later macOS stops honouring it.
- During the 160 ms appear, the card's text is drawn from a raster that is then scaled, not redrawn at each scale. Text
  is slightly softer in those frames, in the same place. From the first settled frame the transform is the identity.
- The Quick Open card keeps its own `QuickOpenField`. Two AppKit fields now exist; they differ in focus and key handling.
- The `FindQueryBar` and `FindFiltersView` sidebar branches had no caller. `FindFiltersView`'s stays; the rounded border
  style is gone with the `TextField`.

## Alternatives rejected
- **Relaxing the render target or masking the field row:** hides a real layout event.
- **Top-aligning the fields:** hides the movement, not the cause.
- **`NSApp.currentEvent` in the delegate for the modifiers:** not set for events sent to a window, so no hosted test
  could prove it.
