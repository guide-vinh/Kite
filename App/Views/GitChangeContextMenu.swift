import SwiftUI

/// A Changes row's context menu: Stage / Unstage / Discard… / Mark resolved for the row (or the selection it belongs
/// to),
/// then the read-only file items (no New, Rename or Trash).
struct GitChangeContextMenu: View {
    let row: GitChangeRow
    let repositoryRoot: URL
    let changes: GitChangesViewModel
    let actions: FileTreeActionsViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        let targets = changes.targets(for: row)
        ForEach(GitChangeRowAction.allCases) { action in
            if targets.contains(where: { $0.actions.contains(action) }) {
                Button(role: action == .discard ? .destructive : nil) {
                    changes.perform(action, on: targets)
                } label: {
                    Text(verbatim: action.title(locale: locale))
                }
            }
        }
        Divider()
        let menu = actions.menu(for: actions.changeTarget(for: row, repositoryRoot: repositoryRoot))
        FileContextMenuContent(menu: menu) { action in
            actions.perform(action, from: menu)
        }
    }
}
