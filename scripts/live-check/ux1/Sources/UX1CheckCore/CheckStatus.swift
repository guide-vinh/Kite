import Foundation

/// The result of one check or sub-check. `needs` = a person or a permission the tool lacks (never faked);
/// `blocked` = the tool could not set the check up (element not found, fixture did not behave), so nothing was judged.
public enum CheckStatus: String, Sendable, Equatable, CaseIterable {
    case pass
    case fail
    case needs
    case blocked

    /// The worst first: a check is as bad as its worst sub-check.
    var severity: Int {
        switch self {
        case .fail: 3
        case .blocked: 2
        case .needs: 1
        case .pass: 0
        }
    }
}

/// One judged part of a check (e.g. "L4a branch popup → pill").
public struct SubResult: Sendable, Equatable {
    public let id: String
    public let status: CheckStatus
    /// Why: what was seen, or what is needed.
    public let reason: String
    /// Measured click-to-result times in milliseconds, where the plan asks for one.
    public let millis: [Double]

    public init(id: String, status: CheckStatus, reason: String, millis: [Double] = []) {
        self.id = id
        self.status = status
        self.reason = reason
        self.millis = millis
    }

    public static func needs(_ id: String, _ what: String) -> SubResult {
        SubResult(id: id, status: .needs, reason: "needs \(what)")
    }

    public static func blocked(_ id: String, _ why: String) -> SubResult {
        SubResult(id: id, status: .blocked, reason: why)
    }
}

/// A finished check: its sub-results, the aggregate and the screenshots taken.
public struct CheckOutcome: Sendable, Equatable {
    public let id: String
    public let title: String
    public let subs: [SubResult]
    public let screenshots: [String]

    public init(id: String, title: String, subs: [SubResult], screenshots: [String] = []) {
        self.id = id
        self.title = title
        self.subs = subs
        self.screenshots = screenshots
    }

    public var status: CheckStatus {
        PassRules.aggregate(subs)
    }
}
