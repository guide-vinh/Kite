import SwiftUI

/// The read-only Changes tab: loading, not-a-repository, unavailable, or the repository header over the change
/// sections (or the "No changes" state). Each row has the read-only file context menu (no New, Rename or Trash).
struct GitPanelView: View {
    let viewModel: GitPanelViewModel
    let icons: FileIconStore
    let actions: FileTreeActionsViewModel

    var body: some View {
        switch viewModel.state {
        case .waitingForEnvironment, .loading:
            LoadingStateView(label: Text("git.loading", tableName: "Workspace"))
        case .notARepository:
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.notARepository,
                title: Text("git.notARepository.title", tableName: "Workspace"),
                message: Text("git.notARepository.message", tableName: "Workspace")
            )
        case .unavailable:
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.gitUnavailable,
                title: Text("git.unavailable.title", tableName: "Workspace"),
                message: Text("git.unavailable.message", tableName: "Workspace")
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
                message: Text("git.clean.message", tableName: "Workspace")
            )
        } else {
            List {
                ForEach(presentation.sections) { section in
                    Section {
                        ForEach(section.rows) { row in
                            GitChangeRowView(row: row, icons: icons)
                                .listRowInsets(Layout.sidebarRowInsets)
                                .contextMenu {
                                    contextMenu(for: row, repositoryRoot: presentation.repositoryRoot)
                                }
                        }
                    } header: {
                        SectionHeaderView(title: section.title, count: section.rows.count)
                    }
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, Layout.changeRowHeight)
            .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 26 pt.
        }
    }

    private func contextMenu(for row: GitChangeRow, repositoryRoot: URL) -> some View {
        let menu = actions.menu(for: actions.changeTarget(for: row, repositoryRoot: repositoryRoot))
        return FileContextMenuContent(menu: menu) { action in
            actions.perform(action, from: menu)
        }
    }
}
