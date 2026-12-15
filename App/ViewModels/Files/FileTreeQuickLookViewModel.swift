import CoreKit
import Foundation
import Observation

/// Quick Look from the Files tree (TREEQL): Space and the row menu open the system panel on the selected row; while
/// it is open the panel follows the selection, ↑ and ↓ typed into the panel move the selection, and Space closes it.
/// The panel closes when the tree goes away (its window closes, another sidebar tab shows): `close()`.
@MainActor
@Observable
final class FileTreeQuickLookViewModel {
    /// The tree's identity towards the presenter (the panel is shared with the terminal's image viewer).
    @ObservationIgnored let followerID = UUID()
    /// The workspace's selection and its setter (set by `FileTreeActionsViewModel`).
    @ObservationIgnored var currentSelection: (@MainActor () -> URL?)?
    @ObservationIgnored var onSelect: (@MainActor (URL?) -> Void)?
    /// Whether the name sheet is open (set by `FileTreeActionsViewModel`).
    @ObservationIgnored var isRenaming: (@MainActor () -> Bool)?

    @ObservationIgnored private let presenter: any QuickLookPresenting
    @ObservationIgnored private let tree: FileTreeViewModel
    @ObservationIgnored private let now: @MainActor () -> ContinuousClock.Instant
    @ObservationIgnored private var lastTypeSelectKey: ContinuousClock.Instant?
    /// The file the panel was last given, so a repeated selection change does not reload it.
    @ObservationIgnored private var shownURL: URL?

    init(
        presenter: any QuickLookPresenting,
        tree: FileTreeViewModel,
        now: @escaping @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now }
    ) {
        self.presenter = presenter
        self.tree = tree
        self.now = now
    }

    var isShowing: Bool {
        presenter.isShowing(for: followerID)
    }

    /// The row menu's Quick Look on `url`.
    func show(_ url: URL) {
        shownURL = url
        presenter.preview([url], at: 0, follower: follower)
    }

    /// Space in the focused tree; `false` when the key is not the tree's (it goes on to the list).
    func space() -> Bool {
        let decision = FileTreeSpaceDecision.decide(
            selection: currentSelection?(),
            isShowing: isShowing,
            isRenaming: isRenaming?() ?? false,
            isTypeSelecting: isTypeSelecting
        )
        switch decision {
        case let .open(url): show(url)
        case .close: close()
        case .passThrough:
            if isTypeSelecting {
                lastTypeSelectKey = now() // A space inside a typed name keeps the type-select going.
            }
            return false
        }
        return true
    }

    /// A key typed in the focused list that is a type-select key (`FileTreeSpaceDecision.isTypeSelectKey`).
    func typeSelectKeyTyped() {
        lastTypeSelectKey = now()
    }

    /// The selection changed (by the list's arrows, a click, or `move`): an open panel shows the new row; with no
    /// row selected it closes.
    func selectionChanged(to url: URL?) {
        guard isShowing, url != shownURL else {
            return
        }
        guard let url else {
            close()
            return
        }
        show(url)
    }

    /// Closes the panel if it shows the tree's file.
    func close() {
        shownURL = nil
        presenter.close(for: followerID)
    }

    private var isTypeSelecting: Bool {
        guard let lastTypeSelectKey else {
            return false
        }
        return now() - lastTypeSelectKey < Timing.treeTypeSelectWindow
    }

    private var follower: QuickLookFollower {
        QuickLookFollower(id: followerID) { [weak self] key in
            self?.handle(key)
        }
    }

    /// A key typed into the panel (it is the key window while open).
    private func handle(_ key: QuickLookKey) {
        switch key {
        case .toggle: close()
        case .next, .previous: move(by: key == .next ? 1 : -1)
        }
    }

    /// Selects the visible row `offset` rows from the selected one (no wrap at either end) and shows it.
    private func move(by offset: Int) {
        let rows = tree.rows
        guard let selection = currentSelection?(),
              let index = rows.firstIndex(where: { DirectoryKey($0.node.url) == DirectoryKey(selection) }),
              rows.indices.contains(index + offset)
        else {
            return
        }
        let url = rows[index + offset].node.url
        onSelect?(url)
        selectionChanged(to: url)
    }
}
