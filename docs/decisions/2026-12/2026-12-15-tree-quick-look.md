# Quick Look from the Files tree: Space and the row menu, folders included, the presenter as data source
- **Date:** 2026-12-15
- **Author:** Lead NEXT0119 (PO full authority 2026-11-24, ADR 2026-12-14 missing-features-order item 2); recorded by the TREEQL Peer

- **Context:** Kite's tree had no Quick Look (audit row F35, plan022-gaps). The brief (TREEQL) asks for Finder's
  behaviour: Space opens and closes the panel, ↑/↓ move the selection while it is open, a row menu item, and the
  panel released correctly when the window closes; reuse `QuickLookPanelPresenter` (G11), no second presenter.
- **Decision:** (1) Folders: Quick Look is enabled on folder rows and shows the folder as Finder does (icon, size,
  date); the item is disabled only on the empty area (project root). (2) Panel control: the data source model, not the
  responder-chain protocol (`acceptsPreviewPanelControl`/`beginPreviewPanelControl`). The tree is a SwiftUI `List`
  with no NSResponder of Kite's own to take control; `QuickLookPanelPresenter` is built once in `AppEnvironment` and
  lives as long as the app, so the panel's unretained `dataSource`/`delegate` never dangle. The presenter is also the
  panel's delegate: `previewPanel(_:handle:)` hands ↑, ↓ and Space (by key code, `QuickLookKeyCode`) to the source it
  follows (`QuickLookFollower`, CoreKit), so the tree moves its selection while the panel is the key window; with no
  follower (the terminal's images, G11) nothing changes. `FileTreeQuickLookViewModel` opens, follows the selection
  and closes the panel; `FileTreeView.onDisappear` closes it (window closed, other sidebar tab). (3) Space goes through
  `ShortcutRegistry.quickLookTreeItem` and `FileTreeKeyAction.quickLook`; `FileTreeSpaceDecision` keeps the space for
  the name sheet and for a type-select (a letter typed less than `Timing.treeTypeSelectWindow`, 1 s, ago). (4) The row
  menu's Quick Look shows the clicked row without changing the selection (a right-click in the tree selects nothing
  today); Changes rows get no Quick Look in this item.
- **Alternatives considered:** Folder item disabled: rejected, Finder shows folders and the panel handles them.
  Responder-chain control: rejected, it needs an AppKit responder in the window's chain at the tree, which the SwiftUI
  list does not give, and a second control path beside G11's data source. Showing all visible rows with an index (the
  panel's own arrows): rejected, the panel's index and the tree's selection would drift apart; Finder shows the
  selection only.
- **Consequences:** The QL panel window's AX title is the panel's name ("Quick Look", "Xem Nhanh"), not the file
  name; live rows find the panel by that title and prove the file by a text inside it (`expect-quicklook`, finisher).
  (5, finisher) The panel is the key window while it is open: ⌘W closes the panel and keeps the project window, as in
  Finder; closing the project window while the panel shows closes the panel (`onDisappear`). When the panel closes
  itself (Esc) with no key window left, `QuickLookKeyReturn` gives the key back to the window it opened over, so the
  first click on a row selects it. While the panel is already open, following the selection does not make it key
  again (a click in the tree keeps the keyboard in the tree). Multi-select
  (missing-features item 4) can hand several URLs to the same follower later. Quick Look on Changes rows is a follow-up.
