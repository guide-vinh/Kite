import SwiftUI

/// `TreeDropView` behind the file tree.
struct TreeDropArea: NSViewRepresentable {
    let drops: FileTreeDropViewModel
    let tree: FileTreeViewModel
    /// The tree's rows now: a change can mean a new list, whose table needs `TreeDropView.offerRowsAsCopies`.
    let rowCount: Int

    func makeNSView(context _: Context) -> TreeDropView {
        TreeDropView()
    }

    func updateNSView(_ view: TreeDropView, context _: Context) {
        view.drops = drops
        view.rowCount = { [tree] in tree.rows.count }
        Task { [weak view] in view?.offerRowsAsCopies() } // After this update: the list is in the window then.
    }
}
