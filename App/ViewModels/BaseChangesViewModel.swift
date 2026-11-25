import CoreKit
import Foundation
import Observation
import os

/// "Against <base>" in a linked worktree's Changes panel (G5-C): what differs between the merge base with its base
/// branch and a snapshot of now (G2's machinery, `GitSnapshotting.changes(since:)`, with the merge base's tree as the
/// baseline). Read-only: nothing here stages, unstages or discards; rows open the same read-only diff tabs as
/// "This session".
///
/// The base is read once when git is attached (a project that is not a linked worktree has none, and the choice stays
/// hidden), and again on every refresh while the list is shown, since a commit on either side moves the merge base.
/// Refreshes are coalesced as "This session"'s are: one at a time, any requests meanwhile cause one follow-up.
@MainActor
@Observable
final class BaseChangesViewModel {
    /// The base; `nil`: not a linked worktree, or no base branch (the choice is hidden).
    private(set) var base: GitWorktreeBase?
    private(set) var state = BaseChangesState.idle
    /// The row the list selects (its diff is in the preview tab).
    private(set) var selection: GitChangeRowID?

    /// Whether the panel shows this list (the filter is "Against <base>"; set by `WorkspaceViewModel`).
    @ObservationIgnored var isShown: @MainActor () -> Bool = { false }
    /// The base went away (the filter falls back to "All changes"; set by `WorkspaceViewModel`).
    @ObservationIgnored var onBaseGone: (@MainActor () -> Void)?
    /// Opens a row's diff; the flag pins it and gives it the keyboard (set by `WorkspaceViewModel`).
    @ObservationIgnored var onOpenDiff: (@MainActor (GitChangeRow, SessionDiffTrees, URL, Bool) -> Void)?
    /// A new snapshot of now: the open diff tabs against that base follow it (set by `WorkspaceViewModel`).
    @ObservationIgnored var onSnapshot: (@MainActor (_ baseline: GitTreeID, _ current: GitTreeID) -> Void)?

    @ObservationIgnored private let projectRoot: URL
    @ObservationIgnored private let git: GitPanelViewModel
    @ObservationIgnored private let errors: WorkspaceErrorReporter
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private var snapshot: (any GitSnapshotting)?
    @ObservationIgnored private var worktrees: (any GitWorktreeManaging)?
    @ObservationIgnored private var hasReadBase = false
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var needsFollowUp = false

    init(projectRoot: URL, git: GitPanelViewModel, errors: WorkspaceErrorReporter, logger: Logger) {
        self.projectRoot = projectRoot
        self.git = git
        self.errors = errors
        self.logger = logger
    }

    /// Git became available (the shell environment is ready): reads the base.
    func attach(snapshot: (any GitSnapshotting)?, worktrees: (any GitWorktreeManaging)?) {
        self.snapshot = snapshot
        self.worktrees = worktrees
        requestRefresh()
    }

    /// The notice lines over the list: the base and its merge base, then the untracked files left out of now.
    var notices: [SessionChangesNotice] {
        guard case let .loaded(base, _, current) = state else {
            return []
        }
        let shortID = String(base.mergeBase.hex.prefix(Limits.shortObjectIDLength))
        var notices: [SessionChangesNotice] = [.comparedWithBase(branch: base.branch, shortID: shortID)]
        if !current.excluded.isEmpty {
            notices.append(.filesExcluded(current.excluded))
        }
        return notices
    }

    // MARK: Rows

    /// The rows of the list on screen.
    var rows: [GitChangeRow] {
        if case let .loaded(_, rows, _) = state {
            return rows
        }
        return []
    }

    func userSelected(_ id: GitChangeRowID?) {
        guard id != selection else {
            return
        }
        selection = id
        if let row = rows.first(where: { $0.rowID == id }) {
            open(row, pinned: false)
        }
    }

    /// A double click or ↩: the row's diff in a permanent tab, with the keyboard.
    func openPermanently(_ row: GitChangeRow) {
        open(row, pinned: true)
    }

    func openSelection() {
        if let row = rows.first(where: { $0.rowID == selection }) {
            open(row, pinned: true)
        }
    }

    private func open(_ row: GitChangeRow, pinned: Bool) {
        guard case let .loaded(base, _, current) = state else {
            return
        }
        onOpenDiff?(row, SessionDiffTrees(baseline: base.tree, current: current.tree), repositoryRoot, pinned)
    }

    // MARK: Refresh

    /// Reads the base again and, while shown, the list; coalesced with one in flight. Nothing until the base was read
    /// once unless the list is shown.
    func requestRefresh() {
        guard worktrees != nil, isShown() || !hasReadBase else {
            return
        }
        if refreshTask != nil {
            needsFollowUp = true
            return
        }
        refreshTask = Task { [weak self] in
            await self?.runRefreshes()
        }
    }

    /// Waits until no refresh is in flight or pending (tests).
    func waitUntilIdle() async {
        while let refreshTask {
            await refreshTask.value
        }
    }

    private func runRefreshes() async {
        repeat {
            needsFollowUp = false
            await refreshOnce()
        } while needsFollowUp
        refreshTask = nil
    }

    private func refreshOnce() async {
        guard let worktrees, isShown() || !hasReadBase else {
            return
        }
        do throws(GitError) {
            let read = try await worktrees.baseTree(of: projectRoot)
            hasReadBase = true
            baseRead(read)
            guard isShown(), let read, let snapshot else {
                return
            }
            try await list(against: read, snapshot)
        } catch {
            hasReadBase = true
            failed(error)
        }
    }

    private func baseRead(_ read: GitWorktreeBase?) {
        guard read != base else {
            return
        }
        base = read
        selection = nil
        if read == nil {
            state = .idle
            onBaseGone?()
        }
    }

    private func list(against base: GitWorktreeBase, _ snapshot: any GitSnapshotting) async throws(GitError) {
        if state.base != base {
            state = .loading(base)
        }
        let result = try await snapshot.changes(since: base.tree, in: projectRoot)
        guard self.base == base else {
            needsFollowUp = true // The base moved meanwhile: read against the new one.
            return
        }
        state = .loaded(base, rows: result.changes.map(GitChangeRow.init(sessionChange:)), current: result.current)
        onSnapshot?(base.tree, result.current.tree)
    }

    /// Shown: the banner says why, and the last good list stays. Not shown (the first read of a project that is not a
    /// repository, say): logged only, the choice stays hidden.
    private func failed(_ error: GitError) {
        logger.error("Changes against the base failed: \(String(describing: error), privacy: .private)")
        guard isShown(), let base else {
            return
        }
        errors.report(error)
        if case .loaded = state {
            return
        }
        state = .failed(base, message: error.errorDescription ?? "")
    }

    /// The Changes panel's repository root: the rows' paths are relative to it.
    var repositoryRoot: URL {
        if case let .ready(presentation) = git.state {
            return presentation.repositoryRoot
        }
        return projectRoot
    }
}
