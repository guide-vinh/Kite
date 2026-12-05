import Foundation

/// Taking tabs out of the strip (close, a terminal moved back, a file deleted), pane by pane (SPLIT): each pane whose
/// shown tab goes shows its nearest remaining tab, and a pane left without tabs un-splits the area
/// (`EditorPaneLayout.normalize(order:)`), the remaining pane taking the keyboard when the emptied one had it.
extension EditorTabsViewModel {
    /// Removes `removed` from the strip. When the focused pane's active tab is among them, the nearest remaining tab of
    /// that pane to its right (else its left) is activated; with none left there, the other pane's tab (the area
    /// un-splits), else the selection's Get Info (or the project summary) is shown.
    func remove(_ removed: [EditorTab]) async {
        let ids = Set(removed.map(\.id))
        guard !ids.isEmpty else {
            return
        }
        let focused = panes.focusedPane
        let focusedNext = activeTabID.flatMap { ids.contains($0) ? successor(of: $0, excluding: ids) : $0 }
        let otherShown = panes.otherActiveTabID.flatMap { ids.contains($0) ? successor(of: $0, excluding: ids) : $0 }
        let activeWasRemoved = activeTabID.map(ids.contains) ?? false
        removed.forEach { $0.diff?.cancel() }
        removed.forEach { $0.imageViewer?.close() }
        tabs.removeAll { ids.contains($0.id) }
        panes.setOtherActive(otherShown)
        let emptied = panes.normalize(order: tabs.map(\.id))
        let next = emptied == focused ? otherShown ?? tabs.first?.id : focusedNext
        if activeWasRemoved || next != activeTabID {
            activeTabID = nil
            if let next {
                await activate(next)
            } else {
                await detail.show(selectionShowingInfo(excluding: removed))
            }
        }
        persist()
    }

    /// The tab shown in `id`'s pane once `ids` are gone: its nearest remaining neighbour in that pane, right first.
    func successor(of id: UUID, excluding ids: Set<UUID>) -> UUID? {
        let pane = panes.pane(of: id)
        let order = panes.tabIDs(in: pane, of: tabs.map(\.id))
        guard let index = order.firstIndex(of: id) else {
            return nil
        }
        let right = order[(index + 1)...].first { !ids.contains($0) }
        let left = order[..<index].last { !ids.contains($0) }
        return right ?? left
    }

    // MARK: Private

    /// The workspace selection for Get Info after the last tab closed; not a closed tab's file whose Get Info did
    /// not apply (a missing file), which would only report a read error.
    private func selectionShowingInfo(excluding removed: [EditorTab]) -> URL? {
        guard let selection = currentSelection?() else {
            return nil
        }
        let closedWithoutInfo = removed.contains { $0.isShowing(selection) && $0.showsInfo != true }
        return closedWithoutInfo ? nil : selection
    }
}
