import Foundation
import Observation

/// The project quick switcher (⌃⌘P, project switcher spec): one instance app-wide, built in `AppEnvironment`. Its card
/// shows in the one window that asked (`isPresented(in:)`); asking in another window moves it there.
///
/// Nothing is read until `present`: the rows derive live from the source while the card is shown, and the folder
/// re-check starts there, in the background, so it never delays them. Selection follows the row's id when rows change
/// and clamps when the row is gone. ↑/↓ stop at the ends and may land on a missing folder, where ↩ does nothing.
@MainActor
@Observable
final class ProjectSwitcherViewModel: QuickOpenFieldModel {
    private(set) var isPresented = false
    /// The window the card was last asked in; kept after it closes, so the rows stay put while the card fades out.
    private(set) var context: ProjectSwitcherContext?
    /// The field's text; a change filters and selects the first row.
    var query = "" {
        didSet {
            if query != oldValue {
                select(rows.first, at: 0)
            }
        }
    }

    private(set) var selectedID: URL?
    /// Where the selection was last placed: it clamps from here when its row disappears.
    private var selectedPosition = 0

    @ObservationIgnored let source: any ProjectSwitcherSource
    @ObservationIgnored let rail: ProjectRailViewModel
    @ObservationIgnored private var activation = ProjectActivationOrder()
    /// Gives the keyboard back to the view that had it before the card took it (set by the card's field).
    @ObservationIgnored var restoreFocus: (@MainActor () -> Void)?
    /// The latest folder re-check (awaited by tests).
    @ObservationIgnored private(set) var folderCheck: Task<Void, Never>?
    /// The latest open of a recent project (awaited by tests).
    @ObservationIgnored var openTask: Task<Void, Never>?

    init(source: any ProjectSwitcherSource, rail: ProjectRailViewModel) {
        self.source = source
        self.rail = rail
    }

    func isPresented(in url: URL) -> Bool {
        isPresented && context?.projectURL == url
    }

    var sections: [ProjectSwitcherSection] {
        guard let context else {
            return []
        }
        return ProjectSwitcherList.sections(
            open: source.openProjects, recents: source.recentProjects, current: context.projectURL,
            activation: activation, query: query
        )
    }

    /// The rows in list order (the selection moves over these).
    var rows: [ProjectSwitcherRow] {
        sections.flatMap(\.rows)
    }

    var selectedIndex: Int? {
        let rows = rows
        guard !rows.isEmpty else {
            return nil
        }
        return rows.firstIndex { $0.id == selectedID } ?? min(selectedPosition, rows.count - 1)
    }

    var selectedRow: ProjectSwitcherRow? {
        let rows = rows
        return selectedIndex.flatMap { rows.indices.contains($0) ? rows[$0] : nil }
    }

    /// Shows the card in `context`'s window with an empty field, closing that window's other cards, or moves it there
    /// from another window (which gets its keyboard back).
    func present(_ context: ProjectSwitcherContext) {
        if isPresented, self.context?.projectURL != context.projectURL {
            restoreFocus?()
        }
        context.closeOtherCards()
        self.context = context
        isPresented = true
        query = ""
        let rows = rows
        let initial = ProjectSwitcherList.initialSelection(in: rows)
        select(initial, at: rows.firstIndex { $0.id == initial?.id } ?? 0)
        startFolderCheck()
    }

    /// Esc, a click outside or ⌃⌘P: closes the card and gives the keyboard back.
    func dismiss() {
        guard isPresented else {
            return
        }
        isPresented = false
        folderCheck?.cancel()
        restoreFocus?()
    }

    /// Closes the card if it is shown in `url`'s window.
    func dismiss(in url: URL) {
        if isPresented(in: url) {
            dismiss()
        }
    }

    /// ↑ (`-1`) / ↓ (`+1`): stops at the first and last row.
    func moveSelection(by delta: Int) {
        let rows = rows
        guard let index = selectedIndex else {
            return
        }
        let target = min(max(index + delta, 0), rows.count - 1)
        select(rows[target], at: target)
    }

    /// Selects `row` (nothing when `nil`), remembering where it sits for the clamp.
    func select(_ row: ProjectSwitcherRow?, at position: Int) {
        selectedID = row?.id
        selectedPosition = position
    }

    /// Starts the folder re-check off the rows' path; a running one is replaced.
    func startFolderCheck() {
        folderCheck?.cancel()
        let source = source
        folderCheck = Task {
            await source.refreshRecents()
        }
    }

    // MARK: Activation order

    /// `url`'s window became key (`ProjectWindowObserver.onBecameKey`).
    func projectActivated(_ url: URL) {
        activation.activate(url)
    }

    /// `url`'s window closed: it leaves the order, and a card shown there goes with it.
    func projectClosed(_ url: URL) {
        activation.remove(url)
        dismiss(in: url)
    }
}
