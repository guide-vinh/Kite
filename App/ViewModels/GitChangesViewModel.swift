import CoreKit
import Foundation
import Observation
import os

/// The staging side of the Changes panel of one workspace (git spec §4, §5): the selection, the row and section
/// actions and the discard card. `GitPanelViewModel` keeps reading the status; this model changes the repository.
///
/// Operations run one at a time (`+Operations`), each against a status read just before it (`GitChangesPlan`; one
/// plain row's stage or unstage uses the status on screen, UX1-09); the list refreshes after every one, success or
/// failure. Nothing is discarded or trashed before the card's destructive
/// button (`+Discard`). Selection identity is `GitChangeRowID`: one file can be in Staged and in Changes.
@MainActor
@Observable
final class GitChangesViewModel: QuickOpenFieldModel {
    private(set) var selection: Set<GitChangeRowID> = []
    /// The discard confirmation (`+Discard`).
    var discard = GitDiscardFlow()
    /// "Mark resolved anyway?" while conflict regions remain (`+MarkResolved`); `nil` otherwise.
    var markResolvedQuestion: GitMarkResolvedQuestion?
    /// The hunk discard card's question (`+Hunks`); `nil`: no card.
    var hunkDiscard: GitHunkDiscardRequest?

    /// The selection was cleared (`nil`), or a file should show; set by `WorkspaceViewModel`.
    @ObservationIgnored var onOpen: (@MainActor (URL?) -> Void)?
    /// Opens a row's diff tab; the flag pins it and gives it the keyboard (set by `WorkspaceViewModel`).
    @ObservationIgnored var onOpenDiff: (@MainActor (GitChangeRow, URL, Bool) -> Void)?
    /// The discard card is about to ask: closes the window's other cards; `false` when it must not open now.
    @ObservationIgnored var makeRoomForCard: (@MainActor () -> Bool)?
    /// Save / Don't Save / Cancel for an untracked file open with unsaved edits; `false` keeps it. Set by
    /// `WorkspaceViewModel`.
    @ObservationIgnored var confirmTrashingItem: (@MainActor (URL) async -> Bool)?
    /// An untracked file went to the Trash (set by `WorkspaceViewModel`).
    @ObservationIgnored var onItemTrashed: (@MainActor (URL) async -> Void)?
    /// The conflict regions left in a file on disk (`ConflictRegionCounter`, set by `WorkspaceViewModel`).
    @ObservationIgnored var countConflicts: (@Sendable (URL) async -> Int)?
    /// Save / Don't Save / Cancel for Mark resolved's files open with unsaved edits; `false` stops it (review C-m5).
    @ObservationIgnored var confirmMarkingResolved: (@MainActor ([URL]) async -> Bool)?
    /// Whether the project is shown in its window: a count that ends while it is hidden asks nothing (review C-m5).
    @ObservationIgnored var isProjectShown: (@MainActor () -> Bool)?
    /// While an optimistic move holds (`+OptimisticHold`, review C-m2, C-m3).
    @ObservationIgnored var optimisticHold: GitOptimisticHold?
    /// Mark resolved's count under way (`+MarkResolved`); `waitUntilIdle` waits for it.
    @ObservationIgnored var markResolvedCheck: Task<Void, Never>?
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
    @ObservationIgnored var hunkWork: Task<Void, Never>?
    /// The section of the row selected last: ⌘A selects in it.
    @ObservationIgnored private var anchorSection: GitSectionKind?
    @ObservationIgnored private var lastPresentation: GitStatusPresentation?
    /// A chip moved this file: its new row gets the selection when the status shows it.
    @ObservationIgnored private var chipMove: (path: GitRepositoryPath, sections: Set<GitSectionKind>)?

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

    /// The list changed the selection. One row opens its diff in the preview tab; several open nothing.
    func userSelected(_ ids: Set<GitChangeRowID>) {
        guard ids != selection else { return }
        chipMove = nil
        if let added = ids.subtracting(selection).first {
            anchorSection = added.section
        }
        selection = ids
        if ids.isEmpty {
            onOpen?(nil)
        } else if ids.count == 1, let row = selectedRows.first, let root = presentation?.repositoryRoot {
            openDiff(of: row, in: root, pinned: false)
        }
    }

    /// ↩: opens the selected row's diff, pinned, with the keyboard in it.
    func openSelection() {
        if let row = selectedRows.first {
            openPermanently(row)
        }
    }

    /// A double click on a row, or ↩: its diff in a permanent tab.
    func openPermanently(_ row: GitChangeRow) {
        if let root = presentation?.repositoryRoot {
            openDiff(of: row, in: root, pinned: true)
        }
    }

    /// A diff tab was activated: the list selects its row (the same file can be on two rows).
    func follow(diff key: DiffTabKey) {
        guard let row = presentation?.sections.lazy.flatMap(\.rows).first(where: { DiffTabKey(row: $0) == key }),
              selection != [row.rowID]
        else { return }
        selection = [row.rowID]
        anchorSection = row.section
    }

    /// A diff header's chip: goes through the same queue as the panel's own buttons. The list then selects the file's
    /// new row, as its tab follows the file there; a row's own button keeps the successor rule.
    func perform(_ action: DiffChipAction, on path: GitRepositoryPath) {
        chipMove = (path, action.targetSections)
        switch action {
        case .stage: enqueue(.stage([path]))
        case .unstage: enqueue(.unstage([path]))
        case .markResolved: markResolved([path])
        }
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
        if selectChipMoveRow(in: new) {
            return
        }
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

    /// `true` when the chip's file has its new row and that row is now selected. The move is forgotten when the file
    /// has no row left; while it is still on its old side the status came before the move, so it waits.
    private func selectChipMoveRow(in new: GitStatusPresentation) -> Bool {
        guard let move = chipMove else { return false }
        let rows = new.sections.flatMap(\.rows).filter { $0.repositoryPath == move.path }
        guard let row = rows.first(where: { move.sections.contains($0.section) }) else {
            if rows.isEmpty {
                chipMove = nil
            }
            return false
        }
        chipMove = nil
        selection = [row.rowID]
        anchorSection = row.section
        return true
    }

    /// An operation failed: the file stays where it is.
    func forgetChipMove() {
        chipMove = nil
    }

    /// The selection and its section, saved before an optimistic move (review B-M2).
    var selectionMemo: (selection: Set<GitChangeRowID>, anchor: GitSectionKind?) {
        (selection, anchorSection)
    }

    /// A failed optimistic move: the rows are back, so the selection made before it is too. A chip's move is
    /// forgotten (its file stays on its side), so the list and the diff tab stay on the same file.
    func restoreSelection(_ memo: (selection: Set<GitChangeRowID>, anchor: GitSectionKind?)) {
        chipMove = nil
        selection = memo.selection
        anchorSection = memo.anchor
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
        case .markResolved: markResolved(paths)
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
