# 0016 — UI redesign in pen.app (Accepted)
- **Status:** Accepted (2026-10-29)
- **Date:** 2026-10-29

## Context
- On 2026-10-29 the user said the current UI is ugly and asked for a redesign.
- Problems listed in the design brief: everything on flat `windowBackgroundColor` (no sidebar material, weak
  hierarchy); a mostly empty centered title in the main area; git status as grey words instead of badges; ad-hoc
  tinted tab pills; generic empty states; no toolbar or title area.

## Decision
- **Design first, in pen.app, by a Design Lead; no code changes in that task.** Output file:
  `design/kite-ui.pen` (on main; brief `docs/slp/briefs/design-ui.md`, not yet committed).
- Scope: every Phase 1 screen (Welcome, Workspace, Changes, states) in light and dark, implementable in
  SwiftUI/AppKit on macOS 14+ with native controls, semantic colours as themed variables, system fonts, SF Symbols,
  and spacing/radius/row-height tokens. No new features.
- Brand sky blue only on Welcome and About ([0015](0015-app-icon-prompt-kite.md)); accent = `controlAccentColor`.
- **Outcome pending:** whether and how the design is implemented is decided after the Design Lead's review.

## Alternatives considered
- **Restyle directly in SwiftUI code without a design pass** — (not recorded in sources).

## Consequences
### Positive
- The look is agreed on visually before any code changes.
### Negative
- Implementation cost is unknown until the design is reviewed.
### Follow-ups
- Design Lead review in `docs/slp/reviews/design-ui.md`; then a decision (Accept / reject) recorded here and in
  `docs/DECISIONS.md`.

## Evidence
- None yet: the design task is in progress.

## References
- [DECISIONS — UI redesign requested](../DECISIONS.md#2026-10-29--ui-redesign-requested)
- Brief `docs/slp/briefs/design-ui.md` (on main, uncommitted at the time of writing; no link from this worktree)

## Status note — 2026-10-29: Accepted
- The user chose round 4, direction B ("Kite Sky"). It is applied in the app: asset colorsets (light and dark) are
  mapped by `App/Theme/KiteTheme.swift`, and the per-screen deltas follow the B spec.
- Three tokens were adjusted minimally so they pass the unchanged contrast guard: TerminalCursor light #1873CC,
  TerminalForeground dark #E1EBF5, AccentText light #1563B4.
- Evidence: `docs/slp/reviews/ui-kite-sky.md`.
