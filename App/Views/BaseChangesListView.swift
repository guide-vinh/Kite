import CoreKit
import SwiftUI

/// "Against <base>" (G5-C): the notice naming the base and its merge base, then the files that differ from the merge
/// base in git's order (`ReadOnlyChangesList`), or the loading, empty or failed state.
struct BaseChangesListView: View {
    let baseChanges: BaseChangesViewModel
    let actions: FileTreeActionsViewModel
    /// The Changes tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus

    @Environment(\.locale) private var locale

    var body: some View {
        switch baseChanges.state {
        case .idle:
            LoadingStateView(label: Text(verbatim: ChangesFilterText.loading(branch, bundle: bundle, locale: locale)))
        case let .loading(base):
            LoadingStateView(label: Text(verbatim: ChangesFilterText.loading(
                base.branch, bundle: bundle, locale: locale
            )))
        case let .failed(base, error):
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.gitUnavailable,
                title: Text(verbatim: ChangesFilterText.failedTitle(base.branch, bundle: bundle, locale: locale)),
                message: Text(verbatim: error.message(locale: locale)),
                placement: .sidebarTop
            )
        case let .loaded(base, rows, _):
            VStack(alignment: .leading, spacing: 0) {
                ChangesNoticeLines(notices: baseChanges.notices)
                if rows.isEmpty {
                    EmptyStateView(
                        style: .compact,
                        systemImage: SymbolName.clean,
                        title: Text(verbatim: ChangesFilterText.emptyTitle(
                            base.branch,
                            bundle: bundle,
                            locale: locale
                        )),
                        message: Text(verbatim: ChangesFilterText.emptyMessage(
                            base.branch, bundle: bundle, locale: locale
                        )),
                        placement: .sidebarTop
                    )
                } else {
                    ReadOnlyChangesList(
                        rows: rows, repositoryRoot: baseChanges.repositoryRoot, selection: selection,
                        openPermanently: baseChanges.openPermanently, openSelection: baseChanges.openSelection,
                        actions: actions, focus: focus
                    )
                }
            }
        }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var branch: String {
        baseChanges.base?.branch ?? ""
    }

    private var selection: Binding<GitChangeRowID?> {
        Binding(
            get: { baseChanges.selection },
            set: { baseChanges.userSelected($0) }
        )
    }
}
