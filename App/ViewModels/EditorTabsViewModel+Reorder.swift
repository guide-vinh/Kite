import Foundation

/// Dragging tabs in the editor strip (DRAGTABS, ADR 2026-12-03-terminal-tabs-drag-between-strips): any tab (file, diff
/// or terminal) drops into a slot of the strip, and a terminal from the panel drops in at the slot it was let go. The
/// files' order is written to the editor's record; the workspace writes the terminals' order
/// (`TerminalTabsViewModel.setEditorAreaOrder`).
extension EditorTabsViewModel {
    /// The strip's terminals, in strip order (their terminal ids).
    var terminalOrder: [UUID] {
        tabs.compactMap(\.terminal?.id)
    }

    /// Drops tab `id` into `slot` (0…`tabs.count`) of the strip; returns whether it moved (not for its own place).
    @discardableResult
    func moveTab(_ id: UUID, toSlot slot: Int) -> Bool {
        var order = tabs
        guard let source = order.firstIndex(where: { $0.id == id }),
              let destination = TabStripDropTarget.destination(from: source, toSlot: slot, count: order.count)
        else {
            return false
        }
        let tab = order.remove(at: source)
        order.insert(tab, at: destination)
        setOrder(order)
        persist()
        return true
    }

    /// Puts `tab` (not yet in the strip) into `slot` of the whole strip, clamped to it, in `pane` (SPLIT).
    func insert(_ tab: EditorTab, atSlot slot: Int, pane: EditorPane) {
        adopt(tab)
        var order = tabs
        order.insert(tab, at: min(max(slot, 0), order.count))
        setOrder(order)
        panes.assign(tab.id, to: pane)
    }
}
