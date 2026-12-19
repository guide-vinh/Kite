import Foundation
import Observation

/// The Files tree's several-row selection (TREEMULTI-A) over the workspace's one selected URL.
///
/// `List` owns the gestures (click, ⌘- and ⇧-click, ⇧↑/⇧↓); `listChanged(_:)` reads each change through
/// `TreeSelection`. One row selected works as before: it goes to the workspace, which opens it (`onSelect`).
/// Several rows open nothing: the workspace keeps the primary row (`onFollow` only when the primary changes). The
/// several rows are shown only while their primary is still the workspace's selection, so a selection made elsewhere
/// (an editor tab activated, a reveal) collapses them to that one row.
@MainActor
@Observable
final class FileTreeSelectionViewModel {
    private(set) var state = TreeSelection()

    /// The workspace's selected URL (set by `WorkspaceViewModel` through `FileTreeActionsViewModel`).
    @ObservationIgnored var currentSelection: (@MainActor () -> URL?)?
    /// Selects one URL (or none) in the workspace and opens it, as a click always did.
    @ObservationIgnored var onSelect: (@MainActor (URL?) -> Void)?
    /// Moves the workspace's selection to the new primary row without opening it.
    @ObservationIgnored var onFollow: (@MainActor (URL) -> Void)?

    @ObservationIgnored private let tree: FileTreeViewModel

    init(tree: FileTreeViewModel) {
        self.tree = tree
        tree.onRowsRebuilt = { [weak self] in
            self?.rowsChanged()
        }
    }

    /// What the list shows as selected.
    var listSelection: Set<URL> {
        current.isMultiple ? current.urls : Set(currentSelection?().map { [$0] } ?? [])
    }

    /// The selected rows in tree order: several, or the workspace's one selected URL.
    var selectedURLs: [URL] {
        let state = current
        guard state.isMultiple else {
            return currentSelection?().map { [$0] } ?? []
        }
        return state.ordered(in: rowURLs)
    }

    var isMultiple: Bool {
        current.isMultiple
    }

    /// The list changed its selection.
    func listChanged(_ urls: Set<URL>) {
        let next = TreeSelection(single: urls.first) // CONTROL: one row only, as before.
        state = next
        guard next.isMultiple else {
            onSelect?(next.primary)
            return
        }
        followPrimary()
    }

    /// ⌘A in the tree: every visible row.
    func selectAll() {
        listChanged(Set(rowURLs))
    }

    /// The workspace's selection moved (any source): rows chosen around another primary are dropped.
    func workspaceSelectionChanged(to url: URL?) {
        if state.primary != url {
            state = TreeSelection(single: url)
        }
    }

    /// The tree's rows changed (a refresh, a fold): rows that vanished drop out.
    func rowsChanged() {
        guard state.isMultiple else { return }
        let next = state.pruned(to: rowURLs)
        guard next != state else { return }
        state = next
        followPrimary()
    }

    /// A row menu opened on `urls` (the selection when the clicked row is in it, else the clicked row): a row outside
    /// several selected rows becomes the selection first, as in Finder (without opening it).
    func menuOpened(on urls: Set<URL>) {
        guard current.isMultiple, urls.count == 1, let url = urls.first, !current.urls.contains(url) else { return }
        state = TreeSelection(single: url)
        followPrimary()
    }

    // MARK: Private

    /// The state when it belongs to the workspace's selection; else that one URL.
    private var current: TreeSelection {
        let selected = currentSelection?()
        return state.primary == selected ? state : TreeSelection(single: selected)
    }

    private var rowURLs: [URL] {
        tree.rows.map(\.id)
    }

    private func followPrimary() {
        guard let primary = state.primary, primary != currentSelection?() else { return }
        onFollow?(primary)
    }
}
