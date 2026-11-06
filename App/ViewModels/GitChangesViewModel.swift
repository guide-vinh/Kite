import CoreKit
import Foundation
import Observation
import os

/// The staging side of the Changes panel of one workspace (git spec §4, §5): the selection, the row and section
/// actions and the discard card. `GitPanelViewModel` keeps reading the status; this model changes the repository.
///
/// Operations run one at a time (`+Operations`), each against a status read just before it (`GitChangesPlan`); the
/// list refreshes after every one, success or failure. Nothing is discarded or trashed before the card's destructive
/// button (`+Discard`). Selection identity is `GitChangeRowID`: one file can be in Staged and in Changes.
@MainActor
@Observable
final class GitChangesViewModel: QuickOpenFieldModel {
    private(set) var selection: Set<GitChangeRowID> = []
    /// The discard confirmation (`+Discard`).
    var discard = GitDiscardFlow()

    /// Opens a row's file in the main area (`nil`: the selection was cleared); set by `WorkspaceViewModel`.
    @ObservationIgnored var onOpen: (@MainActor (URL?) -> Void)?
    /// The discard card is about to ask: closes the window's other cards; `false` when it must not open now.
    @ObservationIgnored var makeRoomForCard: (@MainActor () -> Bool)?
    /// Save / Don't Save / Cancel for an untracked file open with unsaved edits; `false` keeps it. Set by
    /// `WorkspaceViewModel`.
    @ObservationIgnored var confirmTrashingItem: (@MainActor (URL) async -> Bool)?
    /// An untracked file went to the Trash (set by `WorkspaceViewModel`).
    @ObservationIgnored var onItemTrashed: (@MainActor (URL) async -> Void)?
    /// Gives the keyboard back to the view that had it before the card (set by the card's hidden field).
    @ObservationIgnored var restoreFocus: (@MainActor () -> Void)?

    @ObservationIgnored let git: GitPanelViewModel
    @ObservationIgnored let projectRoot: URL
    @ObservationIgnored let files: any FileOperating
    @ObservationIgnored let errors: WorkspaceErrorReporter
    @ObservationIgnored let logger: Logger
    @ObservationIgnored private(set) var services: GitServices?
    @ObservationIgnored var pending: [GitChangesOperation] = []
    @ObservationIgnored var worker: Task<Void, Never>?
    @ObservationIgnored var countsTask: Task<Void, Never>?
    /// The section of the row selected last: ⌘A selects in it.
    @ObservationIgnored private var anchorSection: GitSectionKind?
    @ObservationIgnored private var lastPresentation: GitStatusPresentation?

    init(
        git: GitPanelViewModel,
        projectRoot: URL,
        files: any FileOperating,
        errors: WorkspaceErrorReporter,
        logger: Logger
    ) {
        self.git = git
        self.projectRoot = projectRoot
        self.files = files
        self.errors = errors
        self.logger = logger
        git.onStateChange = { [weak self] state in
            self?.statusChanged(state)
        }
    }

    /// Git became available (the shell environment is ready).
    func attach(_ services: GitServices) {
        self.services = services
    }

    var presentation: GitStatusPresentation? {
        if case let .ready(presentation) = git.state {
            return presentation
        }
        return nil
    }

    // MARK: Selection

    /// The selected rows, in list order.
    var selectedRows: [GitChangeRow] {
        (presentation?.sections ?? []).flatMap(\.rows).filter { selection.contains($0.rowID) }
    }

    /// The list changed the selection. One row opens its file, as a click always has; several open nothing.
    func userSelected(_ ids: Set<GitChangeRowID>) {
        guard ids != selection else { return }
        if let added = ids.subtracting(selection).first {
            anchorSection = added.section
        }
        selection = ids
        if ids.isEmpty {
            onOpen?(nil)
        } else if ids.count == 1 {
            openSelection()
        }
    }

    /// ↩: opens the selected file (round 4 makes this the diff tab).
    func openSelection() {
        guard let row = selectedRows.first, let root = presentation?.repositoryRoot else { return }
        onOpen?(row.url(in: root))
    }

    /// ⌘A: every row of the section the selection is in.
    func selectSection() {
        guard let kind = anchorSection ?? selectedRows.first?.section, let presentation else { return }
        selection = Set(presentation.rows(in: kind).map(\.rowID))
    }

    /// The workspace's selection moved (an editor tab was activated): the list follows, unless it already shows it.
    func follow(_ url: URL?) {
        guard let presentation, let url else { return }
        let root = presentation.repositoryRoot
        guard !selectedRows.contains(where: { $0.url(in: root) == url }) else { return }
        let row = presentation.sections.lazy.flatMap(\.rows).first { $0.url(in: root) == url }
        selection = row.map { [$0.rowID] } ?? []
        anchorSection = row?.section
    }

    /// A row's context menu acts on the whole selection when the row is part of it.
    func targets(for row: GitChangeRow) -> [GitChangeRow] {
        selection.contains(row.rowID) ? selectedRows : [row]
    }

    private func statusChanged(_ state: GitPanelState) {
        guard case let .ready(new) = state else {
            lastPresentation = nil
            selection = []
            return
        }
        defer { lastPresentation = new }
        guard !selection.isEmpty else { return }
        let ids = Set(new.sections.flatMap(\.rows).map(\.rowID))
        let kept = selection.intersection(ids)
        guard kept != selection else { return }
        if kept.isEmpty, let lastPresentation,
           let next = GitChangesSelection.successor(of: selection, old: lastPresentation, new: new)
        {
            selection = [next]
        } else {
            selection = kept
        }
    }

    // MARK: Actions

    /// Whether Git > Stage All has something to do.
    var canStageAll: Bool {
        guard let presentation else { return false }
        return !presentation.rows(in: .unstaged).isEmpty || !presentation.rows(in: .untracked).isEmpty
    }

    /// Whether Git > Unstage All has something to do.
    var canUnstageAll: Bool {
        presentation?.rows(in: .staged).isEmpty == false
    }

    /// Git > Stage All (⌥⌘S).
    func stageAll() {
        guard canStageAll else { return }
        enqueue(.stageAll)
    }

    /// Git > Unstage All (⌥⌘U).
    func unstageAll() {
        guard canUnstageAll else { return }
        enqueue(.unstageAll)
    }

    /// A section's "Stage all" / "Unstage all" link: that section's paths only.
    func performSectionLink(of kind: GitSectionKind) {
        let paths = (presentation?.rows(in: kind) ?? []).map(\.repositoryPath)
        guard !paths.isEmpty else { return }
        switch kind {
        case .staged: enqueue(.unstage(paths))
        case .unstaged, .untracked: enqueue(.stage(paths))
        case .conflicted: break // No link: conflicts are resolved one by one (Mark resolved).
        }
    }

    /// Space: stages what is unstaged and unstages what is staged; conflicted rows are left alone.
    func toggleSelection() {
        let rows = selectedRows
        perform(.stage, on: rows)
        perform(.unstage, on: rows)
    }

    /// A row's button or context menu item, on the rows that offer it.
    func perform(_ action: GitChangeRowAction, on rows: [GitChangeRow]) {
        let matching = rows.filter { $0.actions.contains(action) }
        let paths = matching.map(\.repositoryPath)
        guard !paths.isEmpty else { return }
        switch action {
        case .stage: enqueue(.stage(paths))
        case .unstage: enqueue(.unstage(paths))
        case .markResolved: enqueue(.markResolved(paths))
        case .discard: requestDiscard(matching)
        }
    }

    // MARK: Card keys (`QuickOpenFieldModel`; the card's hidden field has the keyboard)

    /// The card has no text: the hidden field's typing goes nowhere.
    var query: String {
        get { "" }
        set {} // swiftlint:disable:this unused_setter_value
    }

    func moveSelection(by _: Int) {}

    /// ↩ is the default button's key, and the default button is Cancel: it never confirms.
    func confirm() {
        cancelDiscard()
    }

    /// Esc.
    func dismiss() {
        cancelDiscard()
    }
}
