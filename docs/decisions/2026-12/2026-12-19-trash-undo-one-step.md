# Move to Trash from the tree is undone in one step, never over a new item
- **Date:** 2026-12-19
- **Author:** Lead NEXT0120 (brief B4a TREEMULTI-A, PO full authority 2026-11-24); recorded by Peer B4a

- **Context:** With several tree rows selected, Move to Trash acts on all of them (FR-TREE-30). Before this, a trash
  from the tree had no Undo at all. The brief asks for ONE Edit > Undo step that puts all N back, and that Undo must
  not overwrite something created at an old place since.
- **Decision:** One confirmation dialog names the count (`TrashRequest.items`, items inside another selected item are
  dropped). `FileTreeActionsViewModel+Trash` trashes each item and registers ONE undo action ("Move to Trash", EN+VI)
  holding every item whose Trash location is known (`TrashedItem`). Undo moves each back with the new service method
  `FileOperating.moveItem(_:to:root:)` (CoreKit; `FileManagerFileOperator` uses `renamex_np(RENAME_EXCL)`, so an
  occupied old place throws `.nameTaken` atomically and both items stay). A refused item shows the banner
  `FileActionError.putBackRefused`; the rest are put back. No Redo is registered (trashing again would skip the
  confirmation). One item works the same way, so a single trash now also has Undo. `moveItem` is general (any item to
  any URL inside the project) so the tree's move (B3b) can reuse it.
- **Alternatives considered:** One undo action per item: N ⌘Z presses, rejected by the brief. Checking the old place
  before moving back: racy; the exclusive rename refuses atomically. Asking Replace / Keep Both at the old place:
  more UI for a rare case; the item stays in the Trash and Finder's Put Back is still there.
- **Consequences:** An item the system trashed without telling where it went (`trashItem` gives no URL) is not part of
  the Undo. Undo works while the Trash still holds the items; emptied in between, the banner names each one.
