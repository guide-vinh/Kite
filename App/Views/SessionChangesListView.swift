import CoreKit
import SwiftUI

/// "This session" (FR-GIT-23): the notice lines, then the files that differ from the session's baseline, in git's
/// order (`ReadOnlyChangesList`), or the loading, empty or failed state.
struct SessionChangesListView: View {
    let sessionChanges: SessionChangesViewModel
    let actions: FileTreeActionsViewModel
    /// The Changes tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus

    @Environment(\.locale) private var locale

    var body: some View {
        switch sessionChanges.state {
        case .idle, .loading:
            LoadingStateView(label: Text("git.session.loading", tableName: "Git"))
        case let .failed(_, error):
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.gitUnavailable,
                title: Text("git.session.failed.title", tableName: "Git"),
                message: Text(verbatim: error.message(locale: locale)),
                placement: .sidebarTop
            )
        case let .loaded(target, rows, _):
            VStack(alignment: .leading, spacing: 0) {
                ChangesNoticeLines(notices: sessionChanges.notices)
                if rows.isEmpty {
                    EmptyStateView(
                        style: .compact,
                        systemImage: SymbolName.clean,
                        title: Text("git.session.empty.title", tableName: "Git"),
                        message: Text("git.session.empty.message", tableName: "Git"),
                        placement: .sidebarTop
                    )
                } else {
                    ReadOnlyChangesList(
                        rows: rows, repositoryRoot: target.repositoryRoot, selection: selection,
                        openPermanently: sessionChanges.openPermanently, openSelection: sessionChanges.openSelection,
                        actions: actions, focus: focus
                    )
                }
            }
        }
    }

    private var selection: Binding<GitChangeRowID?> {
        Binding(
            get: { sessionChanges.selection },
            set: { sessionChanges.userSelected($0) }
        )
    }
}
