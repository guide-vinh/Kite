# 0037 — Anchored popup card: `QuickOpenCard` placement, and a window-frame probe for the anchor

- Status: Accepted (pending Supervisor review)
- Date: 2026-11-06
- Step: 29B round 1 (git spec §2)

## Context
The branch popup is the first level-3 card that is not centred on the window: it sits under the branch button (x = button
x, y = button bottom + 8), 560 pt wide, and the switch cards replace its content at 420 / 480 / 400 pt.

The brief asks for an anchor or geometry preference from the button into `ProjectWindowContent`. That cannot work: the
sidebar lives in its own `NSHostingView` (`WorkspaceColumnsCoordinator`), and SwiftUI preferences and `Anchor` values stop
at a hosting view's root, so nothing set in the sidebar reaches the window's content.

## Decision
1. **One card, a third placement.** `QuickOpenCard` gains `placement: PopupCardPlacement?` (origin from the window's
   top-leading corner, width, maximum height) beside its top and `size` placements. The scrim, look and motion stay shared. The scrim
   may leave one rect undimmed (`scrimCutout`, default `nil`): the branch button's open chip (spec §13 item 4).
   No second card type.
2. **An AppKit probe measures the button.** `WindowFrameProbe`, in the button's background, hands the view model a closure
   that reads the frame in the window's content. `BranchPopupViewModel.present()` calls it once, so the anchor is right even
   if the rail or the sidebar moved since the last layout. `nil` (the sidebar is hidden) uses the window's leading content
   inset at the same height. The view model stays free of AppKit, like `windowActivator`.
3. **`BranchPopupGeometry` is the pure rule:** width, position, and keeping the card in the window.
4. **One field for every card.** The query field stays in the card, collapsed, while a switch card replaces the list. It
   keeps first responder, so esc and ↩ of every card reach `QuickOpenFieldModel` with no SwiftUI key handling, and focus
   goes back to where it came from when the popup closes. ⌘↩ is no field editor command, so `FocusOnAppearTextField` takes it
   as a key equivalent.

## Consequences
- A later anchored card needs only a `PopupCardPlacement`, and a probe if its anchor is in another hosting view.
- The anchor is read when the popup opens. A window resize while it is up leaves the card at the same top-leading point.
- The overlay measures with `.ignoresSafeArea()`, so its coordinates match the probe's: both start at the window's top edge.

## Rejected
- **`onGeometryChange` in `.global`:** the coordinate space ends at the nested hosting view.
- **A popover (`NSPopover`):** it is not the level-3 card, and it has no scrim.
- **Moving the sidebar out of its `NSHostingView`:** undoes ADR 0035.

> **Amendment 2026-11-07 (step 29B merge fix):** A running switch or stash keeps its card, and every opener (the other cards, the discard card, the branch toggle) does nothing until it ends: only the user's own Esc or Cancel stops a switch, and a stash does not stop at all. `PopupGeometry.room` is the one height rule for anchored cards: their bottom margin is its 16 pt, not `branchPopupEdgeMargin`, which still holds the sides.
