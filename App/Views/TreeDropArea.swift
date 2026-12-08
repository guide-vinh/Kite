import SwiftUI

/// `TreeDropView` behind the file tree.
struct TreeDropArea: NSViewRepresentable {
    let drops: FileTreeDropViewModel
    let tree: FileTreeViewModel

    func makeNSView(context _: Context) -> TreeDropView {
        TreeDropView()
    }

    func updateNSView(_ view: TreeDropView, context _: Context) {
        view.drops = drops
        view.rowCount = { [tree] in tree.rows.count }
    }
}
