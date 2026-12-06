# The sessions board lists every waiting row first, flat; the menu bar keeps its project groups
- **Date:** 2026-12-06
- **Author:** PO (decision D1, approved "ok" 2026-12-06); recorded by the boardorder Peer

- **Context:** The attention matrix (PLAN-021 track 3, `docs/slp/handoff/work/attention/HANDBACK.md`, D1) found that
  the sessions board (G3, ADR 2026-11-25 "the sessions board is an overlay card") reuses the menu bar's per-project
  grouping (`MenuBarSessionsSnapshot`) but shows no project headers. With gamma (waiting) and alpha (Idle) in one
  project and beta (waiting) in another, the board read gamma Needs you, alpha Idle, beta Needs you: an Idle row sat
  between two waiting rows, and nothing on the board explained why.
- **Decision:** The board orders its rows flat: every row that needs the user (`MenuBarSessionState.needsUser`: Needs
  you or Error) first, then the rest. It is a stable partition of the snapshot's rows, so each part keeps today's order
  (groups with a waiting row first, then rail and tab order). The pure function is `SessionsBoardOrder.rows(_:)`
  (`App/Models/SessionsBoardOrder.swift`); `SessionsBoardViewModel.rows` applies it, so the list, ↑/↓, ↩ and Review
  and the live-check `boardRows` all use the same order. The menu bar (`MenuBarSessionsSnapshot`, its headers and
  dividers) is unchanged. "Next session that needs you" keeps its own oldest-first order (`SessionsNeedsYouOrder`).
  FR-TERM-91's statement and acceptance (1) now say so; the attention live-check steps h1, h2, h3 and h5 expect
  `gamma=Needs you; beta=Needs you; alpha`.
- **Alternatives considered:**
  - Keep the shared grouped order (the approved G3 order). Rejected: without headers the grouping is invisible, and an
    Idle row between waiting rows hides the second waiting session below the fold on a long list.
  - Show project headers on the board. Rejected: more height in an overlay card, and the board's job is the waiting
    sessions across projects, not the project structure.
  - Use the oldest-first order of "Next session that needs you" for the waiting part. Rejected: the PO asked for the
    same secondary order as today; the rows' times already show age.
  - Change the menu bar too. Rejected: the menu bar shows project headers, where grouping reads correctly.
- **Consequences:** The board's order and the menu bar's differ when a project has both waiting and other rows. Tests:
  `AppTests/SessionsBoardOrderTests.swift` (an Idle row never between two waiting rows; each part in the snapshot's
  order; the menu bar's groups unchanged) and
  `SessionsBoardViewModelTests.theRowsAreFlatWithEveryWaitingRowFirstWhileTheMenuBarKeepsItsGroups`.
