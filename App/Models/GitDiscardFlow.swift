/// The discard confirmation as a pure state machine (git spec §5), the shape of `BranchSwitchFlow`:
/// `idle → loadingCounts → confirming → idle`. It decides; `GitChangesViewModel` runs what it decides. Only `.confirm`
/// on the card returns `.run`, so nothing destructive can happen before the user's answer.
struct GitDiscardFlow: Sendable, Equatable {
    enum Phase: Sendable, Equatable {
        case idle
        /// The unstaged diff is loading; the card is not up yet.
        case loadingCounts(GitDiscardRequest)
        /// The card is up.
        case confirming(GitDiscardRequest)
    }

    enum Event: Sendable, Equatable {
        /// ⌫, a row's Discard, the menu.
        case request(GitDiscardRequest)
        /// The diff arrived; `nil`: no counts to state.
        case countsLoaded(GitDiscardCounts?)
        /// Cancel, esc, ↩ (Cancel is the default button), a click outside the card.
        case cancel
        /// The destructive button.
        case confirm
    }

    enum Command: Sendable, Equatable {
        case loadCounts(GitChangeRow)
        case run(GitChangesOperation)
    }

    private(set) var phase = Phase.idle

    @discardableResult
    mutating func apply(_ event: Event) -> Command? {
        switch event {
        case let .request(request): start(request)
        case let .countsLoaded(counts): show(counts)
        case .cancel: cancel()
        case .confirm: confirm()
        }
    }

    private mutating func start(_ request: GitDiscardRequest) -> Command? {
        guard phase == .idle else { return nil }
        guard let row = request.countedRow else {
            phase = .confirming(request)
            return nil
        }
        phase = .loadingCounts(request)
        return .loadCounts(row)
    }

    private mutating func show(_ counts: GitDiscardCounts?) -> Command? {
        if case var .loadingCounts(request) = phase {
            request.counts = counts
            phase = .confirming(request)
        }
        return nil
    }

    private mutating func cancel() -> Command? {
        phase = .idle
        return nil
    }

    private mutating func confirm() -> Command? {
        guard case let .confirming(request) = phase else { return nil }
        phase = .idle
        return .run(request.operation)
    }
}
