import CoreKit

/// What the "This session" list shows (`SessionChangesViewModel`). Every state but `idle` names its target, so a list
/// read for another session is never shown as this one's.
enum SessionChangesState: Sendable, Equatable {
    case idle
    case loading(SessionChangesTarget)
    /// The rows in git's order and the snapshot of now they were read against.
    case loaded(SessionChangesTarget, rows: [GitChangeRow], current: GitSnapshot)
    /// The first read for this target failed (a later failure keeps the rows and goes to the banner).
    case failed(SessionChangesTarget, message: String)

    var target: SessionChangesTarget? {
        switch self {
        case .idle: nil
        case let .loading(target), let .loaded(target, _, _), let .failed(target, _): target
        }
    }
}
