import SwiftUI

/// The read-only git changes panel: loading, not-a-repository, unavailable, or header + change sections.
struct GitPanelView: View {
    let viewModel: GitPanelViewModel

    var body: some View {
        switch viewModel.state {
        case .waitingForEnvironment, .loading:
            VStack(spacing: Layout.loadingSpacing) {
                ProgressView()
                    .controlSize(.small)
                Text("git.loading", tableName: "Workspace")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .notARepository:
            emptyState(
                title: Text("git.notARepository.title", tableName: "Workspace"),
                message: Text("git.notARepository.message", tableName: "Workspace"),
                systemImage: SymbolName.notARepository
            )
        case .unavailable:
            emptyState(
                title: Text("git.unavailable.title", tableName: "Workspace"),
                message: Text("git.unavailable.message", tableName: "Workspace"),
                systemImage: SymbolName.gitUnavailable
            )
        case let .ready(presentation):
            VStack(spacing: 0) {
                GitPanelHeaderView(presentation: presentation)
                Divider()
                changes(presentation)
            }
        }
    }

    @ViewBuilder private func changes(_ presentation: GitStatusPresentation) -> some View {
        if presentation.isClean {
            emptyState(
                title: Text("git.clean.title", tableName: "Workspace"),
                message: Text("git.clean.message", tableName: "Workspace"),
                systemImage: SymbolName.clean
            )
        } else {
            List {
                ForEach(presentation.sections) { section in
                    Section {
                        ForEach(section.rows) { row in
                            GitChangeRowView(row: row)
                        }
                    } header: {
                        Text(verbatim: section.title)
                    }
                }
            }
            .listStyle(.sidebar)
        }
    }

    private func emptyState(title: Text, message: Text, systemImage: String) -> some View {
        ContentUnavailableView {
            Label {
                title
            } icon: {
                Image(systemName: systemImage)
            }
        } description: {
            message
        }
        .padding(Layout.panePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
