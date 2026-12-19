# The Files tree's several-row selection is not saved across relaunch
- **Date:** 2026-12-19
- **Author:** Lead NEXT0120 (brief B4a TREEMULTI-A, PO full authority 2026-11-24); recorded by Peer B4a

- **Context:** TREEMULTI-A adds ⌘-click, ⇧-click, ⇧↑/⇧↓ and ⌘A to the Files tree (FR-TREE-30). BRIEF-CHECKLIST asks
  for every new UI state whether it is saved across relaunch, default yes for what the user set on purpose.
- **Decision:** Not saved. `TreeSelection` (App/Models/Files) lives in `FileTreeSelectionViewModel` only, in memory. After
  a relaunch the tree shows the workspace's one selected file as before (the active editor tab's file). The several rows
  are also dropped when the selection moves elsewhere (an editor tab activated, a reveal) and rows that vanish on a
  refresh drop out.
- **Alternatives considered:** Saving the selected paths per project: a several-row selection is a short-lived step
  before one action (copy, trash), as in Finder, which does not restore it either; restoring it would also restore
  rows the next action may not expect and need pruning of paths gone while the app was closed. Rejected.
- **Consequences:** Nothing to migrate or clean up. The relaunch and update-relaunch cells of the pointer matrix are
  pruned for TREEMULTI-A with this reason.
