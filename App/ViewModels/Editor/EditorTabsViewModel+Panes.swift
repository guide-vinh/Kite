import Foundation

/// The editor area split into two side-by-side panes (SPLIT, ADR 2026-12-04 editor-split-panes). Each pane shows its
/// own tabs (`tabs(in:)`) and its own active tab (`activeTab(in:)`); the focused pane's is `activeTab`. A tab moves to
/// the other pane with ⌘\ or the tab menu (`moveToOtherPane`), by a drop on the other pane's strip
/// (`move(_:to:atSlot:)`) or on an edge of the editor area (`dropAtEdge`); the moved tab is shown there with the
/// keyboard. ⌃⌘← / ⌃⌘→ give the keyboard to a pane (`focus(_:)`), and so does a click into the other pane's editor or
/// terminal (`paneTookFocus(tabID:)`).
extension EditorTabsViewModel {
    /// Whether the area shows two panes.
    var isSplit: Bool {
        panes.isSplit
    }

    /// `pane`'s tabs, in strip order.
    func tabs(in pane: EditorPane) -> [EditorTab] {
        tabs.filter { panes.pane(of: $0.id) == pane }
    }

    /// The tab `pane` shows; `nil` while it shows Get Info, the project summary or "No file open".
    func activeTab(in pane: EditorPane) -> EditorTab? {
        panes.activeTabID(in: pane, focusedActive: activeTabID).flatMap(tab(withID:))
    }

    /// Whether tab `id` is on screen (the active tab of either pane).
    func isVisible(_ id: UUID) -> Bool {
        panes.visibleTabIDs(focusedActive: activeTabID).contains(id)
    }

    /// Whether tab `id` can go to the other pane: always while split (the last tab of a pane un-splits the area), and
    /// unsplit only when another tab stays behind.
    func canMoveToOtherPane(_ id: UUID) -> Bool {
        tab(withID: id) != nil && (isSplit || tabs.count > 1)
    }

    /// ⌘\ and the tab menu's Split Right / Move to Other Pane: tab `id` goes to the end of the other pane's strip,
    /// shown
    /// there with the keyboard. Returns whether it moved.
    @discardableResult
    func moveToOtherPane(_ id: UUID) async -> Bool {
        guard canMoveToOtherPane(id) else {
            return false
        }
        let moved = await move(id, to: panes.pane(of: id).other, atSlot: nil)
        if moved {
            focusActiveEditor()
        }
        return moved
    }

    /// Moves tab `id` into `slot` of `pane`'s strip (its end for `nil`). Within its own pane it only reorders (`slot`
    /// counts the tab itself, as the strip shows it); into the other pane the tab becomes that pane's active tab and
    /// the
    /// pane takes the keyboard, its old pane showing its nearest neighbour or un-splitting when it was the last tab.
    /// Returns whether anything changed.
    @discardableResult
    func move(_ id: UUID, to pane: EditorPane, atSlot slot: Int?) async -> Bool {
        guard let tab = tab(withID: id) else {
            return false
        }
        let source = panes.pane(of: id)
        guard source != pane else {
            return slot.map { reorder(id, inPaneToSlot: $0) } ?? false
        }
        let sourceShown = panes.activeTabID(in: source, focusedActive: activeTabID)
        let sourceNext = sourceShown == id ? successor(of: id, excluding: [id]) : sourceShown
        place(tab, at: panes.orderIndex(forSlot: slot ?? Int.max, in: pane, order: tabs.map(\.id), moving: id))
        panes.assign(id, to: pane)
        if panes.normalize(order: tabs.map(\.id)) == nil {
            panes.focus(pane, otherActive: sourceNext)
        }
        await show(id)
        return true
    }

    /// A tab dropped on the leading (`primary`) or trailing (`secondary`) edge of the editor area. Split: it goes to
    /// the end of that pane. Unsplit: it opens that side, every other tab going to the other side. Returns whether
    /// anything changed (a lone tab cannot split).
    @discardableResult
    func dropAtEdge(_ id: UUID, pane: EditorPane) async -> Bool {
        guard canMoveToOtherPane(id), let tab = tab(withID: id) else {
            return false
        }
        guard !isSplit, pane == .primary else {
            return await move(id, to: pane, atSlot: nil)
        }
        let shown = activeTabID == id ? successor(of: id, excluding: [id]) : activeTabID
        place(tab, at: 0)
        tabs.filter { $0.id != id }.forEach { panes.assign($0.id, to: .secondary) }
        panes.focus(.primary, otherActive: shown)
        await show(id)
        return true
    }

    /// A drop in tab `id`'s own pane's strip, into `slot` of that strip (counting the tab itself). Returns whether it
    /// moved (not for its own place).
    @discardableResult
    func reorder(_ id: UUID, inPaneToSlot slot: Int) -> Bool {
        guard let tab = tab(withID: id) else {
            return false
        }
        let pane = panes.pane(of: id)
        let paneOrder = panes.tabIDs(in: pane, of: tabs.map(\.id))
        guard let source = paneOrder.firstIndex(of: id),
              let destination = TabStripDropTarget.destination(from: source, toSlot: slot, count: paneOrder.count)
        else {
            return false
        }
        place(tab, at: panes.orderIndex(forSlot: destination, in: pane, order: tabs.map(\.id), moving: id))
        persist()
        return true
    }

    /// Whether ⌃⌘← / ⌃⌘→ can give the keyboard to `pane`: the area is split and `pane` does not have it.
    func canFocus(_ pane: EditorPane) -> Bool {
        isSplit && panes.focusedPane != pane
    }

    /// Whether `pane`'s shown terminal may take the keyboard on its own as it is shown: unsplit, or `pane` has the
    /// keyboard. The other pane's terminal never does (PANERESTORE): shown there after a relaunch, it would take the
    /// keyboard and its pane from the tab that had them at quit (`paneTookFocus(tabID:)`).
    func mayTakeFocusOnShow(in pane: EditorPane) -> Bool {
        !canFocus(pane)
    }

    /// ⌃⌘← / ⌃⌘→: `pane`'s shown tab (else its first) becomes the active tab, with the keyboard.
    func focus(_ pane: EditorPane) async {
        guard canFocus(pane), let id = panes.otherActiveTabID ?? tabs(in: pane).first?.id else {
            return
        }
        await activate(id)
        focusActiveEditor()
    }

    /// A file dropped on `pane` that already had its tab in the other pane: the tab goes to the pane it was dropped on.
    /// Nothing for `nil`, without a split or when the active tab shows another file.
    func moveActiveTab(showing file: URL, to pane: EditorPane?) async {
        guard let pane, isSplit, let tab = activeTab, tab.isFile, tab.url == file, panes.pane(of: tab.id) != pane
        else { return }
        await move(tab.id, to: pane, atSlot: nil)
    }

    /// The editor or terminal of tab `id` took the keyboard (a click into it): its pane becomes the focused one.
    func paneTookFocus(tabID id: UUID) {
        guard isSplit, id == panes.otherActiveTabID else {
            return
        }
        Task { await activate(id) }
    }

    /// The divider was let go at `fraction` of the area's width (the primary pane's share): kept and remembered.
    func setDividerFraction(_ fraction: Double) {
        panes.fraction = min(max(fraction, 0), 1)
        persistDividerFraction()
    }

    /// Marks the tabs each pane shows as on screen (a diff tab on screen reloads when its file changes).
    func showVisibleTabs() {
        let visible = panes.visibleTabIDs(focusedActive: activeTabID)
        tabs.forEach { $0.diff?.isActive = visible.contains($0.id) }
    }

    /// Starts loading `tab` when a pane shows it before it was ever activated (a restored tab in the pane without the
    /// keyboard, F3), so the pane draws its file instead of the window's Get Info.
    func loadIfNeeded(_ tab: EditorTab?) {
        guard let tab, !tab.isLoaded else {
            return
        }
        Task {
            _ = await tab.load() // The pane shows the file; Get Info follows the focused pane's tab only.
        }
    }

    // MARK: Private

    /// Shows moved tab `id` as the active tab (loading it on its first activation) and writes the strip.
    private func show(_ id: UUID) async {
        if activeTabID != id {
            activeTabID = id
        }
        if isSplit, panes.otherActiveTabID == nil { // The pane left behind shows a tab, not an empty area.
            panes.setOtherActive(tabs(in: panes.focusedPane.other).first?.id)
        }
        await activate(id)
        persist()
    }

    /// Puts `tab` at `index` of the whole order (counted without it).
    private func place(_ tab: EditorTab, at index: Int) {
        var order = tabs.filter { $0.id != tab.id }
        order.insert(tab, at: min(max(index, 0), order.count))
        setOrder(order)
    }
}
