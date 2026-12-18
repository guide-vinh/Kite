import Foundation

/// Terminals in the editor area (TERMTAB, ADR 2026-12-03): a tab lives in the panel or in the editor area's strip
/// (`TerminalTab.isInEditorArea`). Moving it keeps the tab itself, so its session, process, view, scrollback, title,
/// bell, agent state and Chat go with it; only the container that hosts its view changes (`TerminalHostContainerView`
/// adopts the session's view). `tabs` keeps every terminal (the bell, agents, the menu bar, close and quit questions
/// and the restore see them all); the panel shows `panelTabs`, and its selection is always one of them.
///
/// The workspace keeps the editor strip in step (`WorkspaceViewModel+TerminalTabs`): it adds a tab that joined the
/// editor area, removes one that left or closed, and reports which terminal is the editor area's active tab.
extension TerminalTabsViewModel {
    /// The panel's tabs, in display order.
    var panelTabs: [TerminalTab] {
        tabs.filter { !$0.isInEditorArea }
    }

    /// The editor area's terminals, in the order they were opened or moved there.
    var editorAreaTabs: [TerminalTab] {
        tabs.filter(\.isInEditorArea)
    }

    /// The terminal that commands acting on "the current terminal" use (Toggle Chat, ⌃⌘T, Command History's insert,
    /// Send to Coordinator…, Resume AI Session…, Rename Terminal Tab…, Review Session Changes, ⌘T's current folder, the
    /// sessions board's current row): the terminal the user focused last, the editor area's active one or the panel's
    /// selected one. A top-strip terminal acts only while it is the editor area's active tab; else the panel's selected
    /// tab does.
    var actingTabID: UUID? {
        if let id = editorAreaActiveTabID, id == lastFocusedTabID || selectedTabID == nil {
            return id
        }
        return selectedTabID
    }

    /// The tab of `actingTabID`.
    var actingTab: TerminalTab? {
        actingTabID.flatMap { id in tabs.first { $0.id == id } }
    }

    /// Moves panel tab `id` to the editor area; the panel selects its neighbour (or shows its empty state). Returns
    /// the moved tab; `nil` when `id` is not a panel tab.
    @discardableResult
    func moveToEditorArea(id: UUID) -> TerminalTab? {
        let panel = panelTabs
        guard let index = panel.firstIndex(where: { $0.id == id }) else {
            return nil
        }
        let tab = panel[index]
        if renamingTabID == id {
            renamingTabID = nil
        }
        focusClaimTabID = id
        tab.isInEditorArea = true
        if selectedTabID == id {
            let rest = panelTabs
            setPanelSelection(rest.isEmpty ? nil : rest[min(index, rest.count - 1)].id)
        } else {
            updateViewedTab()
        }
        tabsDidChange()
        return tab
    }

    /// Moves editor-area tab `id` back to the panel, into `slot` of its strip (0…`panelTabs.count`; `nil` or beyond:
    /// the end; a drop, DRAGTABS), and selects it there. Returns the moved tab; `nil` when `id` is not in the editor
    /// area.
    @discardableResult
    func moveToPanel(id: UUID, atSlot slot: Int? = nil) -> TerminalTab? {
        guard let tab = tabs.first(where: { $0.id == id && $0.isInEditorArea }) else {
            return nil
        }
        if renamingTabID == id {
            renamingTabID = nil
        }
        focusClaimTabID = id
        tab.isInEditorArea = false
        if editorAreaActiveTabID == id {
            editorAreaActiveTabID = nil
        }
        var panel = panelTabs.filter { $0 !== tab }
        panel.insert(tab, at: min(max(slot ?? panel.count, 0), panel.count))
        setTabOrder(TabStripDropTarget.filling(tabs, where: { !$0.isInEditorArea }, with: panel))
        setPanelSelection(id)
        tabsDidChange()
        return tab
    }

    /// The editor area's active tab changed: `id` is its terminal, `nil` for a file or diff tab, or no tab.
    func editorAreaActivated(_ id: UUID?) {
        let terminalID = id.flatMap { id in tabs.contains { $0.id == id && $0.isInEditorArea } ? id : nil }
        guard terminalID != editorAreaActiveTabID else {
            return
        }
        editorAreaActiveTabID = terminalID
        updateViewedTab()
        persistTabs() // Which terminal the editor area shows comes back on relaunch (LIVE018).
    }

    /// The unfocused editor pane's shown tab changed (SPLIT): `id` is its terminal, `nil` for a file or diff tab, or
    /// none. That terminal is in view too (the bell).
    func editorAreaOtherPaneShown(_ id: UUID?) {
        let terminalID = id.flatMap { id in tabs.contains { $0.id == id && $0.isInEditorArea } ? id : nil }
        guard terminalID != editorAreaOtherPaneTabID else {
            return
        }
        editorAreaOtherPaneTabID = terminalID
        updateViewedTab()
        persistTabs() // Which terminal the other pane shows comes back on relaunch (PANERESTORE).
    }

    /// Whether tab `id` may take the keyboard on its own as it is shown: not while a card is open, not while a pill's
    /// rename field is open (Rename Tab… on another pill selects that tab, and its terminal would take the keys meant
    /// for the field: run 48497137390 t05), and, right after a move, only the moved tab (`focusClaimTabID`), so the
    /// panel's next selection never takes it from the moved one. Not the panel tab held back at launch while an editor
    /// tab keeps the keyboard (`+LaunchKeyboard`, SPLITKEY).
    func mayTakeFocus(tabID id: UUID) -> Bool {
        renamingTabID == nil && (focusClaimTabID == nil || focusClaimTabID == id) && !isHeldAtLaunch(id)
            && mayTakeFocusOnShow()
    }

    /// An explicit request gave editor-area terminal `id` the keyboard (a strip click, Show Next Tab, the acting
    /// terminal): it holds the claim from now on (FOCUSRACE). A claim left by an earlier move whose terminal never
    /// reported its focus (gained and lost before the report ran) would keep it from taking the keyboard as it is
    /// shown. A request for the terminal that already has the keyboard ends every claim instead: its view reports no
    /// change, so its claim would never end and every other terminal would refuse the keyboard as it is shown.
    func claimFocus(tabID id: UUID) {
        focusClaimTabID = focusedTabID == id ? nil : id
    }

    /// File → New Terminal in Editor Area: a tab in the project root, opened and shown in the editor area. Refused room
    /// (git runs) hands the retry to `deferUserTab`, as ⌘T does.
    func newTabInEditorArea() {
        guard canCreateTab else {
            return
        }
        guard makeRoomForUserTab() else {
            deferUserTab { [weak self] in self?.newTabInEditorArea() }
            return
        }
        openTab(workingDirectory: nil, inEditorArea: true)
    }
}
