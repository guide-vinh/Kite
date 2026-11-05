import SwiftUI

/// The read-only Changes tab: loading, not-a-repository, unavailable, or the repository header over the change
/// sections (or the "No changes" state). Each row has the read-only file context menu (no New, Rename or Trash).
/// Rows are selectable: selecting one opens its file (repository root + path) in the main area, through the same
/// workspace selection as the file tree, drawn with the tree's Kite Sky selection style.
struct GitPanelView: View {
    let viewModel: GitPanelViewModel
    let actions: FileTreeActionsViewModel
    let selection: Binding<URL?>
    /// The Changes tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus
    /// A double click on a row: open its file in a permanent editor tab (a single click selects = preview tab).
    let onOpenPermanently: (URL) -> Void

    @FocusState private var isListFocused: Bool
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.sidebarTypography) private var typography

    var body: some View {
        switch viewModel.state {
        case .waitingForEnvironment, .loading:
            LoadingStateView(label: Text("git.loading", tableName: "Workspace"))
        case .notARepository:
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.notARepository,
                title: Text("git.notARepository.title", tableName: "Workspace"),
                message: Text("git.notARepository.message", tableName: "Workspace"),
                link: openInTerminal,
                placement: .sidebarTop
            )
        case .unavailable:
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.gitUnavailable,
                title: Text("git.unavailable.title", tableName: "Workspace"),
                message: Text("git.unavailable.message", tableName: "Workspace"),
                placement: .sidebarTop
            )
        case let .ready(presentation):
            VStack(spacing: 0) {
                GitPanelHeaderView(presentation: presentation)
                changes(presentation)
            }
        }
    }

    @ViewBuilder private func changes(_ presentation: GitStatusPresentation) -> some View {
        if presentation.isClean {
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.clean,
                title: Text("git.clean.title", tableName: "Workspace"),
                message: Text("git.clean.message", tableName: "Workspace"),
                placement: .sidebarTop
            )
        } else {
            List(selection: selection) {
                ForEach(presentation.sections) { section in
                    Section {
                        ForEach(section.rows) { row in
                            let url = row.url(in: presentation.repositoryRoot)
                            SidebarListRow(style: selectionStyle(of: url)) {
                                GitChangeRowView(row: row)
                            }
                            .tag(url)
                            .simultaneousGesture(TapGesture(count: 2).onEnded {
                                onOpenPermanently(url)
                            })
                            .contextMenu {
                                contextMenu(for: row, repositoryRoot: presentation.repositoryRoot)
                            }
                        }
                    } header: {
                        SectionHeaderView(title: section.title, count: section.rows.count)
                    }
                }
            }
            .focused($isListFocused)
            .toolWindowFocus(focus, isFocused: $isListFocused)
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, typography.changeRowHeight)
            .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 26 pt.
        }
    }

    /// The not-a-repository link: a new terminal tab in the project folder (the tree background's Open Terminal Here).
    private var openInTerminal: LabeledAction {
        let menu = actions.menu(for: .treeBackground)
        return LabeledAction(
            title: Text("git.notARepository.openInTerminal", tableName: "Workspace"),
            isEnabled: menu.isEnabled(.openTerminalHere)
        ) {
            actions.perform(.openTerminalHere, from: menu)
        }
    }

    private func selectionStyle(of url: URL) -> RowSelectionStyle {
        RowSelectionStyle(
            isSelected: url == selection.wrappedValue,
            isListFocused: isListFocused,
            isWindowKey: controlActiveState == .key
        )
    }

    private func contextMenu(for row: GitChangeRow, repositoryRoot: URL) -> some View {
        let menu = actions.menu(for: actions.changeTarget(for: row, repositoryRoot: repositoryRoot))
        return FileContextMenuContent(menu: menu) { action in
            actions.perform(action, from: menu)
        }
    }
}
