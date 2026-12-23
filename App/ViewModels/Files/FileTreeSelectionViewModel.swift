import Foundation
import Observation

/// The Files tree's several-row selection (TREEMULTI-A) over the workspace's one selected URL.
///
/// `List` owns the gestures (click, ⌘- and ⇧-click, ⇧↑/⇧↓); `listChanged(_:)` reads each change through
/// `TreeSelection`. One row selected works as before: it goes to the workspace, which opens it (`onSelect`).
/// Several rows open nothing: the workspace keeps the primary row (`onFollow` only when the primary changes). The
/// several rows are shown only while their primary is still the workspace's selection, so a selection made elsewhere
/// (an editor tab activated, a reveal) collapses them to that one row.
///
/// The mouse is Finder's: a press selects a row that is not selected without opening it (`rowPressed`), and the click
/// it ends as opens it (`rowClicked`, or the list's own change when that comes first); a drag leaves it selected only.
/// A row left selected without being opened any other way (a right click outside several rows, the last of several rows
/// to stay) opens at its next plain click too.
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
    /// The primary row while nothing opened it yet: a press, a row menu or the loss of other rows made it primary.
    @ObservationIgnored private var unopened: URL?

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
        let next = current.applying(urls, rows: rowURLs)
        state = next
        guard next.isMultiple else {
            unopened = nil
            onSelect?(next.primary)
            return
        }
        followPrimary()
    }

    /// A plain press on a row that is not selected: it becomes the selection, and nothing opens, as the press may
    /// start a drag (a terminal tab the row is dragged to must stay in front).
    func rowPressed(_ url: URL) {
        state = TreeSelection(single: url)
        unopened = url
        followPrimary()
    }

    /// A click on a row ended: opens the row when it is selected and not opened yet, once. The list reports no change
    /// for a row that is selected already, so a click on a row left selected by a drag or a menu opens it here.
    func rowClicked(_ url: URL) {
        guard unopened == url, currentSelection?() == url, !current.isMultiple else { return }
        unopened = nil
        onSelect?(url)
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
        if unopened != url {
            unopened = nil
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
        unopened = primary
        onFollow?(primary)
    }
}
