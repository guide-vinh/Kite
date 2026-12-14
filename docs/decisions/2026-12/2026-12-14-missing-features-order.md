# Order of the missing basic features in the 0.1.18 batch
- **Date:** 2026-12-14
- **Author:** Supervisor (PO full authority 2026-11-24, batch brief next0118); recorded by Lead NEXT0118

- **Context:** docs/slp/handoff/work/plan022-gaps.md lists basic actions Kite lacks. The 0.1.18 batch takes a first set
  after its fixes (brief docs/slp/handoff/work/next0118/BRIEF.md, Part B).
- **Decision:** In this order, one Peer each: (1) Copy Relative Path beside Copy Path in the tree row menu and the editor
  tab menu; (2) Quick Look from the Files tree (Space on a selected row and the row menu, QLPreviewPanel); (3) move by
  dragging a row onto a folder inside the tree, with Undo, the row-drag highlight defect fixed or proven gone; (4) select
  several rows (⌘-click, ⇧-click) with Copy, Trash and drag of the selection. Further gaps wait for the next batch.
- **Alternatives considered:** Starting with multi-select, which (3) and (4) both build on: rejected, (1) and (2) are
  small and ship value early; (3) lands the single-row move that (4) then extends to a selection.
- **Consequences:** (4) must reuse (3)'s move and Undo; a row-drag highlight fix in (3) is a precondition for (4).
