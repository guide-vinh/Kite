import SwiftUI
import UniformTypeIdentifiers

/// The Files tab: a lazy `List` of the view model's flat visible rows (the view options are in the sidebar's top
/// row, `SidebarHeaderView`). `List` owns the selection (keyboard, accessibility); each row's look comes from
/// `RowSelectionStyle`: the glass plate behind it and the matching prominence for its text.
///
/// Right-click opens the file context menu: on a row for that item, on the empty area for the project root; each
/// row also offers the menu's enabled items as accessibility actions (VoiceOver's Actions). The
/// keymap's Rename key (Return or ⇧F6) and second Move to Trash key (⌫, JetBrains) act on the selected row (handled
/// here, only while the list has focus, `FileTreeKeyAction`); ⌘⌫ is the File menu's Move to Trash, fed by
/// `\.fileTreeActions`, which is published only while the list has focus.
///
/// A press on a row in the key window goes straight to the list's table (`TreeRowPressMonitor`, behind the list in
/// `TreeDropView`): the table selects, takes ⌘- and ⇧-clicks and drags the PRESSED row's file URL (`FileTreeDragItem`),
/// e.g. onto a terminal, which types its path. The press selects a row that is not selected (Finder's rule), so a drag
/// that starts on it drags that row; the file opens only when the press ends as a click (the preview tab), so a drag
/// never covers the terminal it is on its way to. A single click also gives the list the keyboard, so → acts on it
/// (FIXBASICS7); a selection made by the app (reveal, following the editor) does not take the keyboard. A double click
/// on a file row opens it in a permanent tab (`onOpenPermanently`), on a folder row opens or closes the folder; → and
/// ← open and close the selected folder (FIXBASICS). Both come from the monitor's click (`pressTree`), so Return
/// stays Rename (`contextMenu(forSelectionType:primaryAction:)` is not used: its primary action can also fire on
/// Return). The click that activates the window is the rows' own (UX1-12): their first-click chrome and taps do the
/// same there.
///
/// Several rows (TREEMULTI-A): `List` takes ⌘- and ⇧-clicks and ⇧↑/⇧↓, ⌘A selects every visible row
/// (`SelectAllKeyCatcher`), all read through `FileTreeSelectionViewModel`; the row menu, ⌘C and Move to Trash act
/// on all of them, the single-row keys on the primary row.
///
/// Files dragged in from another app are copied into the folder under the pointer (`TreeDropArea`, behind the list).
struct FileTreeView: View {
    let viewModel: FileTreeViewModel
    let selection: Binding<URL?>
    let actions: FileTreeActionsViewModel
    /// The Files tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus
    /// The trailing status letters of changed files (the Changes list's status; round 3).
    var statusLetters = TreeStatusLetters.none
    /// A double click on a file row: open it in a permanent editor tab (a single click selects = preview tab).
    let onOpenPermanently: (URL) -> Void

    @FocusState private var isListFocused: Bool
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.keymap) private var keymap
    @Environment(\.undoManager) private var undoManager
    @Environment(\.uiScale) private var scale

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.isRootLoaded, viewModel.rows.isEmpty {
                EmptyStateView(
                    style: .compact,
                    systemImage: SymbolName.folder,
                    title: Text("tree.empty", tableName: "Workspace"),
                    placement: .sidebarTop
                )
                .contextMenu {
                    contextMenu(for: [])
                }
            } else {
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(TreeDropArea(
            drops: actions.drops, tree: viewModel, rowCount: viewModel.rows.count, pressTree: pressTree
        ))
        .overlay {
            if actions.drops.target?.isRoot(viewModel.root) == true {
                TreeDropHighlight(isWholeTree: true)
            }
        }
        .modifier(FileActionsPresenter(actions: actions))
    }

    private var list: some View {
        ScrollViewReader { proxy in
            rowsList
                .onAppear { scroll(proxy, to: viewModel.revealRequest) }
                .onChange(of: viewModel.revealRequest) { _, request in
                    scroll(proxy, to: request)
                }
        }
    }

    /// A revealed row (open from the system, Reveal in File Tree, a create or rename) is scrolled into view.
    private func scroll(_ proxy: ScrollViewProxy, to request: TreeRevealRequest?) {
        guard let request else {
            return
        }
        proxy.scrollTo(request.url, anchor: .center)
    }

    private var rowsList: some View {
        let selected = actions.selection.listSelection
        return List(selection: listSelection) {
            ForEach(viewModel.rows) { row in
                SidebarListRow(
                    style: selectionStyle(isSelected: selected.contains(row.id)), isDropTarget: isDropTarget(row)
                ) {
                    FileTreeRowView(row: row, status: statusLetters.status(
                        for: row.node.url, isDirectory: row.node.isDirectory
                    )) {
                        Task { await viewModel.toggleExpansion(of: row.node) }
                    }
                }
                .takesFirstClick() // UX1-12: the activating click; in the key window the table has the press.
                .accessibilityActions {
                    accessibilityActions(for: row)
                }
                .tag(row.id)
                // Step 50 W2: onto a terminal. The list drags its rows itself (not `onDrag`, see `FileTreeDragItem`).
                .itemProvider { FileTreeDragItem.provider(for: row.node.url) }
                .simultaneousGesture(TapGesture(count: 1).onEnded { // The activating click (`pressTree` else).
                    isListFocused = true
                })
                .simultaneousGesture(TapGesture(count: 2).onEnded {
                    openByDoubleClick(row.node.url)
                })
            }
        }
        .contextMenu(forSelectionType: URL.self) { urls in
            contextMenu(for: urls)
        }
        .onKeyPress(keys: FileTreeKeyAction.keys(in: keymap), action: handleKey)
        .onKeyPress(phases: .down) { press in // TREEQL: a letter typed starts a type-select, which keeps Space.
            if FileTreeSpaceDecision.isTypeSelectKey(press.characters, modifiers: press.modifiers) {
                actions.quickLook.typeSelectKeyTyped()
            }
            return .ignored
        }
        .onChange(of: selection.wrappedValue) { _, url in
            actions.selection.workspaceSelectionChanged(to: url) // Selected elsewhere: the several rows are dropped.
            actions.quickLook.selectionChanged(to: url) // An open Quick Look panel follows the selection.
        }
        .background {
            SelectAllKeyCatcher(isActive: isListFocused) { // ⌘A: every visible row.
                actions.selection.selectAll()
            }
        }
        .onDisappear { actions.quickLook.close() } // The window closed or another sidebar tab shows.
        .onCopyCommand { // BASICS3 F17: Edit > Copy and ⌘C copy the row as a file.
            actions.copySelection()
            return [] // A provider would add a second, copied file (FileTreeActionsViewModel.copySelection).
        }
        .onPasteCommand(of: [.fileURL]) { _ in _ = actions.paste() } // Reads the clipboard the copy uses.
        // The menu's Paste is on only for files on the general pasteboard; else ⌘V reaches `handleKey` (`.paste`).
        .onAppear { actions.undoManager = undoManager } // BASICS3 F16: Edit > Undo Rename.
        .onChange(of: undoManager) { _, manager in
            actions.undoManager = manager
        }
        .focused($isListFocused)
        .toolWindowFocus(focus, isFocused: $isListFocused)
        .focusedValue(\.fileTreeActions, isListFocused ? actions : nil)
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, typography.treeRowHeight)
        .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 24 pt.
    }

    /// A tree key (`FileTreeKeyAction`) on the selected row; Space is Quick Look's (`FileTreeSpaceDecision`).
    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        let action = FileTreeKeyAction.action(key: press.key, modifiers: press.modifiers, keymap: keymap)
        if action == .paste { // No selection pastes into the project root, as the menu's Paste does.
            return actions.paste() == nil ? .ignored : .handled
        }
        guard let action, actions.hasSelection else {
            return .ignored
        }
        switch action {
        case .paste: return .ignored // Handled above.
        case .rename: actions.renameSelection()
        case .moveToTrash: actions.trashSelection() // Asks first, like the menu item.
        case .expand, .collapse: moveByArrow(opens: action == .expand)
        case .duplicate: actions.duplicateSelection()
        case .quickLook: return actions.quickLook.space() ? .handled : .ignored
        case .open: openSelection()
        }
        return .handled
    }

    /// The tree a press on a row acts on (`TreeRowPressMonitor`): a click gives the tree the keyboard (FIXBASICS7: → ←
    /// then act on the row) and opens a row its press selected, a second click opens it for good.
    private var pressTree: TreeRowPressTree {
        TreeRowPressTree(
            rows: { [viewModel] in viewModel.rows },
            indent: scale.length(Layout.treeIndentPerLevel),
            disclosureWidth: scale.length(Layout.treeDisclosureWidth),
            isSelected: { [actions] url in actions.selection.listSelection.contains(url) },
            pressed: { [actions] url in actions.selection.rowPressed(url) }
        ) { url, clickCount in
            actions.selection.rowClicked(url)
            isListFocused = true
            if clickCount == 2 {
                openByDoubleClick(url)
            }
        }
    }

    /// A double click: a folder opens or closes (FIXBASICS), a file opens in a permanent tab.
    private func openByDoubleClick(_ url: URL) {
        Task {
            if await !viewModel.toggleFolder(at: url) {
                onOpenPermanently(url)
            }
        }
    }

    /// ⌘↓ on the selected row (Finder's Open): a folder opens, a file opens in a permanent tab.
    private func openSelection() {
        guard let url = selection.wrappedValue else {
            return
        }
        Task {
            if await !viewModel.openRow(at: url) {
                onOpenPermanently(url)
            }
        }
    }

    /// → or ← on the selected row (`FileTreeViewModel.moveByArrow`); ← may select the folder the row is in.
    private func moveByArrow(opens: Bool) {
        guard let url = selection.wrappedValue else {
            return
        }
        Task {
            if let parent = await viewModel.moveByArrow(opens: opens, at: url) {
                selection.wrappedValue = parent
            }
        }
    }

    /// The menu of `urls` (`List` passes the selection when the clicked row is in it, else the clicked row).
    private func contextMenu(for urls: Set<URL>) -> some View {
        Task { actions.selection.menuOpened(on: urls) } // After the build: a row outside the selection becomes it.
        let menu = actions.menu(for: actions.treeTarget(for: urls))
        return FileContextMenuContent(menu: menu) { action in
            actions.perform(action, from: menu)
        }
    }

    /// The row's context menu items as accessibility actions (VoiceOver's Actions): the menu belongs to the list
    /// (`contextMenu(forSelectionType:)`), so a row offers no AXShowMenu of its own.
    private func accessibilityActions(for row: FileTreeRow) -> some View {
        let menu = actions.menu(for: .treeItem(row.node), canPaste: false) // Never reads the clipboard per row.
        return ForEach(menu.enabledItems) { item in
            Button {
                actions.perform(item.action, from: menu)
            } label: {
                Text(item.action.title, tableName: "Workspace")
            }
        }
    }

    private func isDropTarget(_ row: FileTreeRow) -> Bool {
        actions.drops.target?.covers(row, root: viewModel.root) ?? false
    }

    /// The list's selection: several rows, or the workspace's one selected URL (`FileTreeSelectionViewModel`).
    private var listSelection: Binding<Set<URL>> {
        Binding(
            get: { actions.selection.listSelection },
            set: { actions.selection.listChanged($0) }
        )
    }

    private func selectionStyle(isSelected: Bool) -> RowSelectionStyle {
        RowSelectionStyle(
            isSelected: isSelected,
            isListFocused: isListFocused,
            isWindowKey: controlActiveState == .key
        )
    }
}
