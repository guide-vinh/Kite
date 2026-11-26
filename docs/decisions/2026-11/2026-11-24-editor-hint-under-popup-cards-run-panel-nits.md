# Editor hint under popup cards, Run panel nits (POL1; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-24
- **Author:** POL1; Supervisor, PO full authority 2026-11-24

- **Editor empty-state hint under popup cards.**
  - *Context:* the full-matrix layout audit had 22 contrast findings that predate S47 (S47-2 report). 17 come from
    the empty editor's hint ("Open folder", "Search everywhere"): a sliver showed beside the project switcher's and
    Search Everywhere's cards, and in High Contrast the hint under the scrim was dimmed below AA. The other 5 are the
    same hint under the branch popup's scrim. `CoveredTextProbe` never fires for SwiftUI text, because the hosting
    view that draws the text also draws the card and the scrim.
  - *Decision:* the hint hides while the project switcher (in this project's window), Search Everywhere or Quick Open
    is open (`hidesEditorEmptyState`), as it already did under Command History and the discard / amend cards. The
    audit also skips the contrast of text under the frontmost popup card's scrim (`ModalScrimCover`, AppTests): the
    last active `QuickOpenScrimView` in the window counts, and only while its card is presented. Text inside its card
    and text on the undimmed cutout (the branch button) are still judged. Text under the scrim is not readable
    content by design.
  - *Alternatives considered:* change only the audit. Rejected: that hides a real, visible sliver. Do nothing.
    Rejected: the findings stay as audit noise forever.
  - *Consequences:* the hint fades back with the card (`Motion.popupDismiss`, as before). A test (`ModalScrimCoverTests`)
    proves that faint text with no scrim, under a closing card's scrim, or inside the card is still found. Limit: a
    text drawn above the scrim but outside the card (none today) would be skipped too.
- **Run panel header buttons share one glyph.**
  - *Context:* the Tasks refresh button used `arrow.triangle.2.circlepath` and Problems' Run Again used
    `arrow.clockwise` (S47-2 open item).
  - *Decision:* both use `SymbolName.runRefresh` = `arrow.clockwise`, the standard macOS reload glyph.
  - *Alternatives considered:* the two-arrow circle for both. Rejected: elsewhere in Kite that glyph means "changed on
    disk" and branch progress. Keep two glyphs. Rejected: two looks for the same header-button role.
  - *Consequences:* Run Again and refresh look alike; their help tags and accessibility labels still tell them apart.
- **Vietnamese "Script" group header stays.**
  - *Context:* the EN header is "Scripts" and the VI one is "Script".
  - *Decision:* keep "Script". Vietnamese nouns do not inflect for plural, and it sits beside the tool names "Make"
    and "Swift" as a header, so "SCRIPT" reads naturally.
  - *Alternatives considered:* "Các script" (wordy for a header), or "Tập lệnh" (for developers, less clear than the
    loanword "script", as the VI UI keeps "commit" and "terminal").
  - *Consequences:* no string change.
