import SwiftUI

/// The Changes tab: loading, not-a-repository, unavailable, or the staging list (`GitChangesListView`), or the
/// "No changes" state. The branch is the sidebar header's button (`SidebarBranchButton`), never repeated here.
struct GitPanelView: View {
    let viewModel: GitPanelViewModel
    let changes: GitChangesViewModel
    let actions: FileTreeActionsViewModel
    /// The workspace's selected file.
    let selectedURL: URL?
    /// The Changes tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus
    /// A double click on a row: open its file in a permanent editor tab (a single click selects = preview tab).
    let onOpenPermanently: (URL) -> Void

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
            changes(presentation)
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
            GitChangesListView(
                presentation: presentation, changes: changes, actions: actions, selectedURL: selectedURL, focus: focus,
                onOpenPermanently: onOpenPermanently
            )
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
}
