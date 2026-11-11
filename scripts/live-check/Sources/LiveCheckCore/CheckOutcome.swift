import Foundation

/// The result of one check.
public enum CheckOutcome: Sendable, Equatable {
    case pass(String)
    case fail(String)
    case needsPerson(String)
    case notRun(String)

    /// The honest outcome of a catalog id that has no implementation yet.
    public static let noImplementation = CheckOutcome.notRun("no implementation yet")

    public var status: String {
        switch self {
        case .pass: "PASS"
        case .fail: "FAIL"
        case .needsPerson: "PERSON"
        case .notRun: "NOT RUN"
        }
    }

    public var reason: String {
        switch self {
        case let .pass(text), let .fail(text), let .needsPerson(text), let .notRun(text): text
        }
    }

    public var isFailure: Bool {
        if case .fail = self {
            return true
        }
        return false
    }
}
