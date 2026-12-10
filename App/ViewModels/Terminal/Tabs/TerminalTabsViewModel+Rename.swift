import Foundation

/// Rename Tab (FR-TERM-17): a double-click on a pill, its context menu's "Rename Tab…" or File → "Rename Terminal
/// Tab…" shows an inline field in the pill (`renamingTabID`). Return or a click elsewhere commits, Escape cancels; an
/// empty name clears the custom name. The name lives on `TerminalTab.customName`.
extension TerminalTabsViewModel {
    /// File → Rename Terminal Tab… is enabled while there is an acting tab (`actingTab`: the terminal focused last, in
    /// the panel or the editor area), its chip is on screen (an editor-area tab is the active one there; a panel tab
    /// needs the Terminal tool window shown) and no field is open.
    var canRenameSelectedTab: Bool {
        guard let tab = actingTab, renamingTabID == nil else {
            return false
        }
        return tab.isInEditorArea || isPanelShown
    }

    /// Selects the tab and shows its rename field (another open field is dropped without committing).
    func beginRename(id: UUID) {
        guard tabs.contains(where: { $0.id == id }) else {
            return
        }
        RenameFocusTrace.log("beginRename selectedWas=\(selectedTabID == id)")
        select(id: id)
        renamingTabID = id
    }

    func beginRenameSelectedTab() {
        if canRenameSelectedTab, let id = actingTabID {
            beginRename(id: id)
        }
    }

    /// Return, or a click elsewhere: gives the tab `name` (empty or blank: back to the automatic title) and closes
    /// the field. Ignored unless `id`'s field is the open one, so a late focus loss after Escape changes nothing.
    func commitRename(id: UUID, name: String) {
        RenameFocusTrace.log("commitRename open=\(renamingTabID == id) nameLength=\(name.count)")
        guard renamingTabID == id else {
            return
        }
        renamingTabID = nil
        tabs.first { $0.id == id }?.rename(to: name)
        tabsDidChange()
    }

    /// Escape: closes the field and keeps the name the tab had.
    func cancelRename(id: UUID) {
        RenameFocusTrace.log("cancelRename open=\(renamingTabID == id)")
        if renamingTabID == id {
            renamingTabID = nil
        }
    }
}
