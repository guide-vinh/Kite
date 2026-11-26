import Foundation

/// The result of one check.
public enum CheckOutcome: Sendable, Equatable {
    case pass(String)
    case fail(String)
    case needsPerson(String)
    case notRun(String)
    /// Focus-safe mode (brief LC4): the check needs input and the copy was not frontmost whenever it was tried, so it
    /// is waiting for focus. Never a failure: a person brings the copy to the front, or runs it.
    case queued(String)

    /// The reason prefix of every QUEUED line.
    public static let waitingForFocus = "waiting for focus"

    /// The honest outcome of a catalog id that has no implementation yet.
    public static let noImplementation = CheckOutcome.notRun("no implementation yet")

    public var status: String {
        switch self {
        case .pass: "PASS"
        case .fail: "FAIL"
        case .needsPerson: "PERSON"
        case .notRun: "NOT RUN"
        case .queued: "QUEUED"
        }
    }

    public var reason: String {
        switch self {
        case let .pass(text), let .fail(text), let .needsPerson(text), let .notRun(text), let .queued(text): text
        }
    }

    public var isFailure: Bool {
        if case .fail = self {
            return true
        }
        return false
    }
}
