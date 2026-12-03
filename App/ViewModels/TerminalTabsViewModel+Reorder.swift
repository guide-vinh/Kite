import Foundation

/// Reordering terminal tabs (DRAGTABS, ADR 2026-12-03-terminal-tabs-drag-between-strips). `tabs` holds every terminal
/// (`+Placement`); the panel's order is `panelTabs`' and the editor area's is `editorAreaTabs`', each kept in its own
/// places of `tabs` (`TabStripDropTarget.filling`), so reordering one strip never moves the other's tabs. Both orders
/// are written for the restore.
extension TerminalTabsViewModel {
    /// Drops panel tab `id` into `slot` (0…`panelTabs.count`) of the panel's strip; nothing for its own place.
    func movePanelTab(id: UUID, toSlot slot: Int) {
        var panel = panelTabs
        guard let source = panel.firstIndex(where: { $0.id == id }),
              let destination = TabStripDropTarget.destination(from: source, toSlot: slot, count: panel.count)
        else {
            return
        }
        let tab = panel.remove(at: source)
        panel.insert(tab, at: destination)
        setPanelOrder(panel)
    }

    /// The editor strip's terminals are now in `ids`' order (a drag in the editor strip, a drop there): the editor
    /// area's tabs take that order, written for the restore. Ids of no editor-area terminal are ignored.
    func setEditorAreaOrder(_ ids: [UUID]) {
        let upper = editorAreaTabs
        let ordered = ids.compactMap { id in upper.first { $0.id == id } }
        let rest = upper.filter { tab in !ordered.contains { $0 === tab } }
        let order = ordered + rest
        guard order.map(\.id) != upper.map(\.id) else {
            return
        }
        setTabOrder(TabStripDropTarget.filling(tabs, where: \.isInEditorArea, with: order))
        tabsDidChange()
    }

    /// The panel's tabs are now in `order` (all of `panelTabs`), written for the restore.
    func setPanelOrder(_ order: [TerminalTab]) {
        setTabOrder(TabStripDropTarget.filling(tabs, where: { !$0.isInEditorArea }, with: order))
        tabsDidChange()
    }
}
