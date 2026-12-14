# A file opened from outside the tree takes the selection, so no row stays selected
- **Date:** 2026-12-14
- **Author:** Lead NEXT0118 (brief DROPOPEN4, PO full authority 2026-11-24); recorded by Peer DROPOPEN4

- **Context:** DROPOPEN hand-back, visible defect (a): after a file from outside the project opened (a drop, or File >
  Open File... case 2 of FR-PRJ-11), the tree kept its old row selected, and a click on that row did not bring its file
  back: the selection did not change, so the click changed nothing. FR-PRJ-11 said "the tree selection stays". An
  activated tab already moves the selection to its file (`EditorTabsViewModel.onActivate`), also for a file the tree
  does not show; only a new tab opened by `FileOpenRouter` without `selects` left it.
- **Decision:** `FileOpenRouter.show` calls `WorkspaceViewModel.selectionFollows(_:)` after opening a delivery that does
  not select (a file outside the project): the selection becomes that file, as for an activated tab. FR-PRJ-11 and
  FR-PRJ-15 say so; `FileOpenRouterTests` expects it (renamed `...AndTakesTheSelection`).
- **Alternatives considered:** Keeping the selection and making a click on the selected row open its file again: the
  tree would go on showing a row whose file is not in front. Setting the selection to `nil`: the Changes list and the
  file actions read the same selection, and an activated outside tab already sets it to its file; one rule is simpler.
- **Consequences:** The file actions that need a tree row (`node(at:)`) find none and do nothing, as after activating an
  outside tab. Files inside the project still reveal and select their row.
