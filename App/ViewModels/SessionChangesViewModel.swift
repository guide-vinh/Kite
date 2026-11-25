import CoreKit
import Foundation
import Observation
import os

/// "This session" in the Changes panel (G2, FR-GIT-23): the filter, the session target, and the list of what changed
/// since its baseline. Read-only: nothing here stages, unstages or discards.
///
/// The filter is per workspace, in memory, and falls back to "All changes" when the target goes away. Refreshes are
/// coalesced as the status's are (`GitPanelViewModel`): one `changes(since:)` at a time, any requests meanwhile cause
/// one follow-up. The service is `Sendable` and runs off the main thread.
@MainActor
@Observable
final class SessionChangesViewModel {
    private(set) var filter = ChangesFilter.all
    private(set) var state = SessionChangesState.idle
    /// The row the list selects (its diff is in the preview tab).
    private(set) var selection: GitChangeRowID?

    /// Opens a row's session diff; the flag pins it and gives it the keyboard (set by `WorkspaceViewModel`).
    @ObservationIgnored var onOpenDiff: (@MainActor (GitChangeRow, SessionDiffTrees, URL, Bool) -> Void)?
    /// A new snapshot of now: the open session diff tabs of that baseline follow it (set by `WorkspaceViewModel`).
    @ObservationIgnored var onSnapshot: (@MainActor (_ baseline: GitTreeID, _ current: GitTreeID) -> Void)?
    /// The filter changed (G5-C: "Against <base>" reads its list; set by `WorkspaceViewModel`).
    @ObservationIgnored var onFilterChange: (@MainActor (ChangesFilter) -> Void)?

    @ObservationIgnored private let terminal: TerminalTabsViewModel
    @ObservationIgnored private let git: GitPanelViewModel
    @ObservationIgnored private let errors: WorkspaceErrorReporter
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private var service: (any GitSnapshotting)?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var needsFollowUp = false

    init(terminal: TerminalTabsViewModel, git: GitPanelViewModel, errors: WorkspaceErrorReporter, logger: Logger) {
        self.terminal = terminal
        self.git = git
        self.errors = errors
        self.logger = logger
    }

    /// Git became available (the shell environment is ready).
    func attach(_ service: (any GitSnapshotting)?) {
        self.service = service
        requestRefresh()
    }

    // MARK: Target

    /// The session shown, or `nil`: no filter, and the command is disabled (`unavailableReason`).
    var target: SessionChangesTarget? {
        SessionTargetChoice.target(
            tabs: choiceTabs, selectedTabID: terminal.selectedTabID, repositoryRoot: repositoryRoot
        )
    }

    /// Why there is no target; `nil` while there is one.
    var unavailableReason: SessionChangesUnavailableReason? {
        guard target == nil else {
            return nil
        }
        if case .notARepository = git.state {
            return SessionTargetChoice.unavailableReason(tabs: choiceTabs, isRepository: false)
        }
        return SessionTargetChoice.unavailableReason(tabs: choiceTabs, isRepository: true)
    }

    /// The target Review Session Changes would show once the tab `id` is selected, when it is that tab's own session
    /// (G3, the sessions board's Review); `nil` when the tab has no baseline here (the choice would fall back to
    /// another tab's).
    func target(forTab id: UUID) -> SessionChangesTarget? {
        let target = SessionTargetChoice.target(tabs: choiceTabs, selectedTabID: id, repositoryRoot: repositoryRoot)
        return target?.tabID == id ? target : nil
    }

    /// Why the tab `id` cannot be reviewed (`target(forTab:)` is `nil`), by the same rules as `unavailableReason`
    /// over that tab alone; `nil` while it can.
    func unavailableReason(forTab id: UUID) -> SessionChangesUnavailableReason? {
        guard target(forTab: id) == nil else {
            return nil
        }
        let isRepository = if case .notARepository = git.state {
            false
        } else {
            true
        }
        return SessionTargetChoice.unavailableReason(
            tabs: choiceTabs.filter { $0.id == id },
            isRepository: isRepository
        )
    }

    /// Whether the panel lists this session (the filter is on and there is a target).
    var showsSession: Bool {
        filter == .session && target != nil
    }

    /// The notice lines over the list, for the target the list was read for.
    var notices: [SessionChangesNotice] {
        guard case let .loaded(target, _, current) = state else {
            return []
        }
        var notices: [SessionChangesNotice] = []
        // One entry per path, now's reason first: a file left out of both is counted once.
        let nowPaths = Set(current.excluded.map(\.path))
        let excluded = current.excluded + target.baseline.excluded.filter { !nowPaths.contains($0.path) }
        if !excluded.isEmpty {
            notices.append(.filesExcluded(excluded))
        }
        if target.baseline.takenAfterStart {
            notices.append(.takenAfterStart)
        }
        let others = SessionTargetChoice.otherSessions(tabs: choiceTabs, target: target)
        notices += others.map { .otherSession(name: $0) }
        return notices
    }

    // MARK: Filter

    func select(_ filter: ChangesFilter) {
        guard filter != self.filter else {
            return
        }
        self.filter = filter
        requestRefresh()
        onFilterChange?(filter)
    }

    /// The linked worktree's base went away (G5-C): "Against <base>" falls back to "All changes".
    func baseGone() {
        if filter == .base {
            select(.all)
        }
    }

    /// Review Session Changes (FR-GIT-25): "This session"; `false` (nothing changes) without a target.
    func reviewSessionChanges() -> Bool {
        guard target != nil else {
            return false
        }
        if filter == .session {
            requestRefresh() // Already shown: read it again.
        } else {
            select(.session)
        }
        return true
    }

    /// The target may have changed (the panel watches it): a new one reloads, none falls back to "All changes" (from
    /// "This session"; "Against <base>" does not need a session).
    func targetChanged() {
        guard let target else {
            if filter == .session {
                filter = .all
            }
            state = .idle
            selection = nil
            return
        }
        guard state.target != target else {
            return // The list is this target's already; the panel's refresh triggers keep it fresh.
        }
        selection = nil
        requestRefresh()
    }

    // MARK: Rows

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

    /// The rows of the list on screen.
    var rows: [GitChangeRow] {
        if case let .loaded(_, rows, _) = state {
            return rows
        }
        return []
    }

    private func open(_ row: GitChangeRow, pinned: Bool) {
        guard case let .loaded(target, _, current) = state else {
            return
        }
        let trees = SessionDiffTrees(baseline: target.baseline.tree, current: current.tree)
        onOpenDiff?(row, trees, target.repositoryRoot, pinned)
    }

    // MARK: Refresh

    /// Asks for a refresh while "This session" is shown; coalesced with one in flight.
    func requestRefresh() {
        guard showsSession, service != nil else {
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
        guard showsSession, let target, let service else {
            return
        }
        if state.target != target {
            state = .loading(target)
        }
        do throws(GitError) {
            let result = try await service.changes(since: target.baseline.tree, in: target.baseline.folder)
            guard self.target == target else {
                needsFollowUp = true // The session changed meanwhile: read the new one.
                return
            }
            let rows = result.changes.map(GitChangeRow.init(sessionChange:))
            state = .loaded(target, rows: rows, current: result.current)
            onSnapshot?(target.baseline.tree, result.current.tree)
        } catch {
            logger.error("Session changes failed: \(String(describing: error), privacy: .private)")
            guard self.target == target else {
                needsFollowUp = true
                return
            }
            errors.report(error)
            if case .loaded = state {
                return // Keep the last good list; the banner says why it is not fresh.
            }
            state = .failed(target, message: error.errorDescription ?? "")
        }
    }

    /// The tab's changed files for Send to Coordinator… (G9): read once from its baseline, whatever the panel shows;
    /// `.notTracked` without one. A failure goes to the banner.
    func handoffChanges(forTab id: UUID) async -> HubHandoffChanges {
        guard let target = target(forTab: id), let service else {
            return .notTracked
        }
        do throws(GitError) {
            return try await .listed(service.changes(since: target.baseline.tree, in: target.baseline.folder).changes)
        } catch {
            logger.error("Handoff changes failed: \(String(describing: error), privacy: .private)")
            errors.report(error)
            return .unreadable
        }
    }

    private var repositoryRoot: URL? {
        if case let .ready(presentation) = git.state {
            return presentation.repositoryRoot
        }
        return nil
    }

    private var choiceTabs: [SessionTargetChoice.Tab] {
        terminal.tabs.map { SessionTargetChoice.Tab(id: $0.id, name: $0.displayTitle, baseline: $0.sessionBaseline) }
    }
}
