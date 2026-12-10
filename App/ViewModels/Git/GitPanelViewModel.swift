import CoreKit
import Foundation
import Observation
import os

/// The status of one project's git changes panel (staging is `GitChangesViewModel`).
///
/// Refreshes are coalesced: at most one `status` call is in flight; any number of requests that arrive meanwhile
/// cause exactly one follow-up refresh.
@MainActor
@Observable
final class GitPanelViewModel {
    private(set) var state: GitPanelState = .waitingForEnvironment {
        didSet {
            let letters = TreeStatusLetters(state: state)
            if letters != treeStatusLetters {
                treeStatusLetters = letters
            }
            onStateChange?(state)
            // An optimistic status (and its rollback) is for the list only: git has not run yet, so a diff tab that
            // followed it would read the new side too early (review B-M1). The refresh after the operation tells all.
            guard !isSettingOptimisticStatus else { return }
            othersAreBehind = false
            onCommitStateChange?(state)
            onDiffStateChange?(state)
        }
    }

    /// The file tree's status letters, from the same status (round 3; rebuilt only when the status changes).
    private(set) var treeStatusLetters = TreeStatusLetters.none

    /// Called after each refresh whose repository root differs from the previous one (`nil`: not a repository,
    /// or git is unavailable). The workspace forwards it to the file tree for `.gitignore` filtering.
    @ObservationIgnored var onRepositoryRootChange: (@MainActor (URL?) async -> Void)?
    /// Called after every state change (`GitChangesViewModel` keeps its selection in step with the rows).
    @ObservationIgnored var onStateChange: (@MainActor (GitPanelState) -> Void)?
    /// The same, for `CommitViewModel` (Amend's limits, the merge message).
    @ObservationIgnored var onCommitStateChange: (@MainActor (GitPanelState) -> Void)?
    /// The same, for the diff tabs (they follow their file between sides and refresh).
    @ObservationIgnored var onDiffStateChange: (@MainActor (GitPanelState) -> Void)?

    @ObservationIgnored private let projectRoot: URL
    @ObservationIgnored private let errors: WorkspaceErrorReporter
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private var service: (any GitService)?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var needsFollowUp = false
    @ObservationIgnored private var repositoryRoot: URL?
    @ObservationIgnored private var hasReportedRoot = false
    /// The status the panel shows (`.ready`), optimistic moves included; `nil` otherwise. A single plain row's stage
    /// or unstage plans against it instead of reading the status first (UX1-09).
    @ObservationIgnored private(set) var shownStatus: GitRepositoryStatus?
    /// While an optimistic move's operation runs, refresh results wait (`mayShow`).
    @ObservationIgnored private var isHoldingOptimisticStatus = false
    /// Changes when a move starts or ends, so a read that overlapped either is recognised.
    @ObservationIgnored private var optimisticEpoch = 0
    /// While `state` is set to an optimistic status or its rollback: only `onStateChange` (the list) is told.
    @ObservationIgnored private var isSettingOptimisticStatus = false
    /// A move worked, so the list shows a status the diff tabs and the commit area have not heard yet; the refresh
    /// after it tells them, and so does a failed one (review C-m4).
    @ObservationIgnored private var othersAreBehind = false

    init(projectRoot: URL, errors: WorkspaceErrorReporter, logger: Logger) {
        self.projectRoot = projectRoot
        self.errors = errors
        self.logger = logger
    }

    /// The number of changed files: the Changes chip's badge and title (FR-GIT-07); the rail tile reads the same
    /// `GitStatusPresentation.changedFileCount`. 0 unless a status is shown.
    var changedFileCount: Int {
        if case let .ready(presentation) = state {
            return presentation.changedFileCount
        }
        return 0
    }

    /// Git became available (the shell environment is ready): shows the loading state and reads the status.
    func attach(_ service: any GitService) {
        guard self.service == nil else { return }
        self.service = service
        logger.log(level: GitPanelTrace.level, "Git panel: attached, reading the first status")
        state = .loading
        requestRefresh()
    }

    /// Whether `attach(_:)` gave the panel its service (before it, the panel waits and refreshes do nothing).
    var isAttached: Bool {
        service != nil
    }

    /// Asks for a refresh; coalesced with any refresh in flight. Does nothing before `attach(_:)`.
    func requestRefresh() {
        guard service != nil else { return }
        if refreshTask != nil {
            needsFollowUp = true
            return
        }
        refreshTask = Task { [weak self] in
            await self?.runRefreshes()
        }
    }

    /// Waits until no refresh is in flight or pending.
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

    // MARK: Optimistic moves (UX1-09)

    /// Shows `status` now, before the operation that makes it true has run. Until `endOptimisticStatus`, no refresh
    /// result is shown: one read before the operation finished would put the row back for a moment.
    func showOptimisticStatus(_ status: GitRepositoryStatus) {
        isHoldingOptimisticStatus = true
        optimisticEpoch += 1
        showForListOnly(status)
    }

    /// The operation ended. On failure `restoring` is the status from before it, shown again at once (the row goes
    /// back); either way the caller then requests the refresh that shows what git really says. A rollback is not news
    /// to the diff tabs and the commit area (they never saw the move); a success is, until a refresh tells them.
    func endOptimisticStatus(restoring previous: GitRepositoryStatus?) {
        isHoldingOptimisticStatus = false
        optimisticEpoch += 1
        if let previous {
            showForListOnly(previous)
        } else {
            othersAreBehind = true
        }
    }

    /// A failed read keeps the shown status: the diff tabs and the commit area hear it if a move left them behind.
    private func tellOthersIfBehind() {
        guard othersAreBehind else { return }
        othersAreBehind = false
        onCommitStateChange?(state)
        onDiffStateChange?(state)
    }

    /// The diff tabs and the commit area never saw the optimistic status, so its rollback is not theirs either.
    private func showForListOnly(_ status: GitRepositoryStatus) {
        isSettingOptimisticStatus = true
        defer { isSettingOptimisticStatus = false }
        shownStatus = status
        state = .ready(GitStatusPresentation(status: status))
    }

    /// `false` for a read that overlapped an optimistic move: it may predate the operation, so it is dropped and a
    /// later refresh (requested when the operation ends) shows the real status.
    private func mayShow(readStartedAt epoch: Int) -> Bool {
        guard !isHoldingOptimisticStatus, epoch == optimisticEpoch else {
            needsFollowUp = needsFollowUp || !isHoldingOptimisticStatus
            return false
        }
        return true
    }

    private func refreshOnce() async {
        guard let service else { return }
        let started = ContinuousClock.now
        let epoch = optimisticEpoch
        logger.log(level: GitPanelTrace.level, "Git panel: status read started")
        do throws(GitError) {
            let status = try await service.status(at: projectRoot)
            let elapsed = (ContinuousClock.now - started).inMilliseconds
            logger.log(
                level: GitPanelTrace.level,
                "Git panel: status read in \(elapsed, format: .fixed(precision: 0), privacy: .public) ms"
            )
            guard mayShow(readStartedAt: epoch) else { return }
            shownStatus = status
            state = .ready(GitStatusPresentation(status: status))
            await updateRepositoryRoot(status.root)
        } catch .notARepository {
            guard mayShow(readStartedAt: epoch) else { return }
            logger.info("Project folder is not a git repository")
            shownStatus = nil
            state = .notARepository
            await updateRepositoryRoot(nil)
        } catch {
            logger.error("Git status failed: \(String(describing: error), privacy: .private)")
            // Not reported when the read overlapped an optimistic move (review B-m2): it is dropped like a good read
            // would be. The read after the move (requested when it ends, or by `mayShow`) reports it if it lasts.
            guard mayShow(readStartedAt: epoch) else { return }
            errors.report(error)
            if case .ready = state {
                tellOthersIfBehind()
                return // Keep showing the last good status.
            }
            shownStatus = nil
            state = .unavailable
            await updateRepositoryRoot(nil)
        }
    }

    private func updateRepositoryRoot(_ root: URL?) async {
        guard !hasReportedRoot || root != repositoryRoot else { return }
        hasReportedRoot = true
        repositoryRoot = root
        await onRepositoryRootChange?(root)
    }
}
