# POL1 round 2: branch popup hint, Run row glyphs, menu bar leftovers (Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-24
- **Author:** Supervisor, PO full authority 2026-11-24

- **The editor hint also hides under the branch popup.**
  - *Context:* after POL1 the audit skipped the hint under the branch popup's scrim, but a dimmed sliver of it
    ("…ywhere") still showed beside the card.
  - *Decision:* `hidesEditorEmptyState` includes `branchPopup.isPresented`.
  - *Alternatives considered:* leave it to the audit skip. Rejected: that hides a visible sliver.
  - *Consequences:* every popup card that leaves part of the hint visible now hides it.
- **Run task glyphs are fitted into their column.**
  - *Context:* at the row's point size the hammer (Make) is wider than the 16 pt glyph column. It reached about
    3 pt further left than the box and the Swift glyphs.
  - *Decision:* the glyph is drawn resizable and scaled to fit the column (column width × the glyph point size).
  - *Alternatives considered:* a leading-aligned glyph. Rejected: the hammer would then crowd the task name. A
    narrower Make symbol. Rejected: no clearer SF Symbol exists for "build target".
  - *Consequences:* the hammer and the Swift glyph are drawn slightly smaller; every task row icon lines up on both
    edges.
- **Menu bar: the "now" time in Vietnamese is "bây giờ".**
  - *Context:* "vừa xong" means "just finished", which is wrong on a Working row.
  - *Decision:* use "bây giờ". The other time strings ("%lld phút", "%lld giờ", "chưa tới một phút") are neutral and
    stay. EN "now" stays.
  - *Alternatives considered:* "vừa mới" (it still reads as a past event).
  - *Consequences:* the change is in the VI string only.
- **Menu bar: Codex rows have their own mark.**
  - *Context:* Codex rows borrowed Claude Code's sparkle.
  - *Decision:* `SymbolName.menuBarCodex` = `chevron.left.forwardslash.chevron.right`, a neutral code glyph in
    `SecondaryLabel`. Claude Code keeps the sparkle in `ClaudeBadge`.
  - *Alternatives considered:* `terminal`. Rejected: it reads as a plain shell tab. A brand logo. Rejected: not allowed.
  - *Consequences:* the terminal pill still shows the sparkle for Codex. That is out of this scope and can follow.
- **Menu bar: the VI chip "Đang chờ bạn" stays.**
  - *Context:* the chip was suspected of crowding its row.
  - *Decision:* keep "Đang chờ bạn". The renders (`s52-panel-*-vi-*`, both sizes, light and dark) show no crowding:
    a long name truncates before the chip, and the chip is no wider than "Đang xử lý".
  - *Alternatives considered:* "Chờ bạn". Kept in reserve: no need shown, and it is the terminal pill's wording too.
  - *Consequences:* none.
