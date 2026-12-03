import CoreGraphics
import CoreKit
import Foundation
import Observation
import os

/// The branch popup of one workspace (git spec §2): the list, the query, the selection and the keys; the switch flow is
/// in `BranchPopupViewModel+Switching`. Branches load off the main thread each time the popup opens; a popup closed
/// during a load stays closed. Every key of every card reaches this model through the one query field
/// (`QuickOpenFieldModel`), which stays first responder until the popup closes.
@MainActor
@Observable
final class BranchPopupViewModel: QuickOpenFieldModel {
    /// The list's load.
    enum Loading: Sendable, Equatable {
        case idle
        /// Waiting for git. `showsSkeleton`: `Timing.gitProgressDelay` has passed.
        case loading(showsSkeleton: Bool)
        /// Git failed; the error row words the error in its `\.locale`'s language.
        case failed(GitError)
    }

    private(set) var isPresented = false
    /// The field's text; every change filters again. Refused while a card replaces the list, before it is stored: under
    /// `@Observable` a `didSet` that assigned the old value back would call itself until the stack ran out.
    var query: String {
        get { acceptedQuery }
        set {
            guard newValue != acceptedQuery, flow.phase == .list else { return }
            acceptedQuery = newValue
            rebuild(resettingSelection: true)
        }
    }

    private var acceptedQuery = ""
    private(set) var content = BranchPopupContent()
    private(set) var selectedIndex = 0
    private(set) var loading = Loading.idle
    /// The switch flow's state; `.list` while the list is simply open.
    var flow = BranchSwitchFlow()
    /// The button's frame when the popup opened (window coordinates from the top); `nil`: the sidebar is hidden.
    private(set) var buttonFrame: CGRect?

    /// The button's frame in the window (set by the button's probe, `WindowFrameProbe`; `nil` while it is not shown).
    @ObservationIgnored var buttonFrameProvider: (@MainActor () -> CGRect?)?
    /// Gives the keyboard back to the view that had it (set by the field).
    @ObservationIgnored var restoreFocus: (@MainActor () -> Void)?

    @ObservationIgnored let git: GitPanelViewModel
    @ObservationIgnored let projectRoot: URL
    @ObservationIgnored let logger: Logger
    @ObservationIgnored let progressDelay: Duration
    @ObservationIgnored var service: (any GitBranchManaging)?
    /// The trust step before a switch, stash or create (GITTRUST); `nil`: they run without asking.
    @ObservationIgnored var trust: RepositoryTrustGate?
    @ObservationIgnored var operationTask: Task<Void, Never>?
    @ObservationIgnored var progressTask: Task<Void, Never>?
    /// Counts the switches: a command stopped by Cancel must not touch the flow of the next one.
    @ObservationIgnored var operationID = 0
    @ObservationIgnored private(set) var loadTask: Task<Void, Never>?
    @ObservationIgnored private var skeletonTask: Task<Void, Never>?
    @ObservationIgnored private var branches: [GitBranch] = []
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    /// The popup view's `\.locale` (`use(locale:)`): the rows' dates and the HEAD row's title are worded in it.
    @ObservationIgnored private var locale = Locale.current

    init(
        projectRoot: URL,
        git: GitPanelViewModel,
        logger: Logger,
        progressDelay: Duration = Timing.gitProgressDelay,
        now: @escaping @Sendable () -> Date = { Date() },
        calendar: Calendar = .current
    ) {
        self.projectRoot = projectRoot
        self.git = git
        self.logger = logger
        self.progressDelay = progressDelay
        self.now = now
        self.calendar = calendar
    }

    /// The popup view's language: the rows follow it, not the process's (renders in Vietnamese, an English process).
    func use(locale: Locale) {
        guard locale != self.locale else { return }
        self.locale = locale
        rebuild(resettingSelection: false)
    }

    /// What HEAD allows, from the last status; `nil` while there is nothing to list (not a repository, no status yet).
    var context: BranchPopupContext? {
        BranchPopupContext(state: git.state)
    }

    /// What the keys do now: `confirm()` acts on it and the footer shows it.
    var keys: BranchPopupKeys {
        BranchPopupKeys(content: content, selectedIndex: selectedIndex, context: context, phase: flow.phase)
    }

    /// The popup can open: the Git menu's item and the shortcut do nothing otherwise.
    var isAvailable: Bool {
        service != nil && context != nil
    }

    /// Git became available (the shell environment is ready). `trust`: the trust step (GITTRUST).
    func attach(_ service: any GitBranchManaging, trust: RepositoryTrustGate? = nil) {
        self.service = service
        self.trust = trust
    }

    /// The button, ⌃⇧` and Git > Branches…: opens the popup, or closes it.
    func toggle() {
        if isPresented {
            dismiss()
        } else {
            present()
        }
    }

    /// Opens the list with an empty query and loads the branches.
    func present() {
        guard !isPresented, isAvailable else { return }
        flow = BranchSwitchFlow()
        query = ""
        branches = []
        buttonFrame = buttonFrameProvider?()
        isPresented = true
        rebuild(resettingSelection: true)
        load()
    }

    /// The error row's Retry, and each opening: reads the branches again. Returns the task (awaited by tests).
    @discardableResult
    func load() -> Task<Void, Never>? {
        loadTask?.cancel()
        skeletonTask?.cancel()
        guard let service, let context else { return nil }
        guard !context.isUnborn else { // Only the unborn branch is listed.
            loading = .idle
            return nil
        }
        loading = .loading(showsSkeleton: false)
        skeletonTask = Task { [weak self, progressDelay] in
            do {
                try await Task.sleep(for: progressDelay)
            } catch {
                return // Cancelled: the list arrived, or the popup closed.
            }
            self?.showSkeleton()
        }
        let task = Task { [weak self, projectRoot] in
            do throws(GitError) {
                let branches = try await service.branches(in: projectRoot)
                self?.finishLoad(.success(branches))
            } catch {
                self?.finishLoad(.failure(error))
            }
        }
        loadTask = task
        return task
    }

    private func showSkeleton() {
        if loading == .loading(showsSkeleton: false) {
            loading = .loading(showsSkeleton: true)
        }
    }

    private func finishLoad(_ result: Result<[GitBranch], GitError>) {
        guard isPresented, !Task.isCancelled else { return }
        skeletonTask?.cancel()
        switch result {
        case let .success(branches):
            self.branches = branches
            loading = .idle
            rebuild(resettingSelection: true)
        case let .failure(error):
            logger.error("Listing branches failed: \(String(describing: error), privacy: .private)")
            loading = .failed(error)
        }
    }

    /// Hides the popup at once, whatever it shows, and stops its load.
    func close() {
        guard isPresented else { return }
        isPresented = false
        loadTask?.cancel()
        skeletonTask?.cancel()
        loading = .idle
        flow = BranchSwitchFlow()
        restoreFocus?()
    }

    // MARK: Keys (`QuickOpenFieldModel`)

    /// ↑ (`-1`) / ↓ (`+1`): clamped to the rows, in the list only.
    func moveSelection(by delta: Int) {
        guard keys.movesSelection else { return }
        selectedIndex = min(max(selectedIndex + delta, 0), content.selectableCount - 1)
    }

    /// ↩: the selected row in the list, the confirmation on the stash card; nothing elsewhere.
    func confirm() {
        switch flow.phase {
        case .list:
            confirmSelection()
        case .confirmStash:
            confirmStash()
        default:
            break
        }
    }

    /// ⌘↩: creates from the typed name, wherever the selection is.
    func confirmAlternate() -> Bool {
        if flow.phase == .list {
            createFromQuery()
        }
        return true
    }

    /// Esc: closes the list, or cancels what the card shows.
    func dismiss() {
        apply(.cancel)
    }

    /// Another card is opening: the popup closes as Esc would close it, the stash question included, so nothing is
    /// stashed. Running git is left alone: only the user's own Esc or Cancel stops it, and `isRunning` keeps other
    /// cards shut until it ends.
    func yieldToOtherCard() {
        guard isPresented, !isRunning else { return }
        if case .confirmStash = flow.phase {
            apply(.cancel) // Back to the refused card; the next cancel closes it.
        }
        apply(.cancel)
    }

    /// A switch or a stash is running and its card must stay: no other card opens until it ends (ADR 0037).
    var isRunning: Bool {
        flow.phase.isRunning
    }

    /// A click outside the card: like Esc, except that a running git command only stops on an explicit Cancel.
    func scrimClicked() {
        if !flow.phase.isRunning {
            dismiss()
        }
    }

    /// A click on `row`, or ↩ on it. The current branch just closes.
    func confirm(_ row: BranchPopupRow) {
        guard flow.phase == .list else { return }
        if row.isCurrent {
            close()
        } else if context?.isBlocked == false {
            apply(.start(BranchSwitchTarget(name: row.title, action: .existing)))
        }
    }

    /// A click on the create row, ↩ on it or ⌘↩: creates the typed name and switches to it.
    func createFromQuery() {
        guard flow.phase == .list, let row = content.createRow, row.isEnabled else { return }
        apply(.start(BranchSwitchTarget(name: row.name, action: .create)))
    }

    private func confirmSelection() {
        switch keys.returnAction {
        case .nothing:
            break
        case .close:
            close()
        case let .switchBranch(name):
            apply(.start(BranchSwitchTarget(name: name, action: .existing)))
        case .create:
            createFromQuery()
        }
    }

    private func rebuild(resettingSelection: Bool) {
        guard let context else {
            content = BranchPopupContent()
            return
        }
        content = BranchPopupContent(
            branches: branches, query: query, context: context,
            environment: BranchPopupContent.Environment(
                now: now(), calendar: calendar, bundle: LocalizedBundle.bundle(for: locale), locale: locale
            )
        )
        if resettingSelection {
            selectedIndex = content.initialSelection(query: query)
        }
    }
}
