import SwiftUI

/// The Files tab: a lazy `List` of the view model's flat visible rows (the view options are in the sidebar's top
/// row, `SidebarHeaderView`). `List` owns the selection (keyboard, accessibility); each row's look comes from
/// `RowSelectionStyle`: the Kite Sky fill behind it and the matching prominence for its text.
///
/// Right-click opens the file context menu: on a row for that item, on the empty area for the project root. Return
/// renames the selected row (handled here, only while the list has focus); ⌘⌫ is the File menu's Move to Trash,
/// fed by `\.fileTreeActions`, which is published only while the list has focus.
struct FileTreeView: View {
    let viewModel: FileTreeViewModel
    let selection: Binding<URL?>
    let icons: FileIconStore
    let actions: FileTreeActionsViewModel

    @FocusState private var isListFocused: Bool
    @Environment(\.controlActiveState) private var controlActiveState

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.isRootLoaded, viewModel.rows.isEmpty {
                EmptyStateView(
                    style: .compact,
                    systemImage: SymbolName.folder,
                    title: Text("tree.empty", tableName: "Workspace")
                )
                .contextMenu {
                    contextMenu(for: [])
                }
            } else {
                list
            }
        }
        .modifier(FileActionsPresenter(actions: actions))
    }

    private var list: some View {
        List(selection: selection) {
            ForEach(viewModel.rows) { row in
                let style = selectionStyle(of: row)
                FileTreeRowView(row: row, icons: icons) {
                    Task { await viewModel.toggleExpansion(of: row.node) }
                }
                .environment(\.backgroundProminence, style.prominence)
                .tag(row.id)
                .listRowInsets(Layout.sidebarRowInsets)
                .listRowBackground(SelectionBackgroundView(style: style))
            }
        }
        .contextMenu(forSelectionType: URL.self) { urls in
            contextMenu(for: urls)
        }
        .onKeyPress(keys: [renameShortcut.keyEquivalent]) { press in
            guard press.modifiers == renameShortcut.eventModifiers, actions.hasSelection else {
                return .ignored
            }
            actions.renameSelection()
            return .handled
        }
        .focused($isListFocused)
        .focusedValue(\.fileTreeActions, isListFocused ? actions : nil)
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, Layout.treeRowHeight)
        .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 24 pt.
    }

    private var renameShortcut: Shortcut {
        ShortcutRegistry.shortcut(for: .renameItem)
    }

    private func contextMenu(for urls: Set<URL>) -> some View {
        let menu = actions.menu(for: actions.treeTarget(for: urls))
        return FileContextMenuContent(menu: menu) { action in
            actions.perform(action, from: menu)
        }
    }

    private func selectionStyle(of row: FileTreeRow) -> RowSelectionStyle {
        RowSelectionStyle(
            isSelected: row.id == selection.wrappedValue,
            isListFocused: isListFocused,
            isWindowKey: controlActiveState == .key
        )
    }
}
