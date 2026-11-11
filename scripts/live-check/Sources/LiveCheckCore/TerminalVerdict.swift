import Foundation

/// Collects what a terminal/window check saw: each requirement it checked (with the concrete value), the parts only a
/// person can judge, and turns them into the outcome. Any failed requirement fails the check. With none failed, a
/// check that still has person parts is "needs a person" (naming what the agent checked and what is left), never a
/// pass; only a check with every part checked passes. Parts already in the catalog's `manualParts` are not added here
/// (the result line names those).
public struct TerminalVerdict: Sendable, Equatable {
    public private(set) var evidence: [String] = []
    public private(set) var failures: [String] = []
    public private(set) var personParts: [String] = []

    public init() {}

    /// Records one requirement: `what` is the expectation, `seen` the value read from the copy.
    public mutating func require(_ holds: Bool, _ what: String, seen: String) {
        if holds {
            evidence.append("\(what) (\(seen))")
        } else {
            failures.append("\(what): saw \(seen)")
        }
    }

    /// Records a value that is reported but not judged.
    public mutating func note(_ text: String) {
        evidence.append(text)
    }

    /// Records a part that only a person can judge, with the reason.
    public mutating func person(_ part: String) {
        personParts.append(part)
    }

    public var hasFailed: Bool {
        !failures.isEmpty
    }

    public var outcome: CheckOutcome {
        let seen = evidence.joined(separator: "; ")
        if !failures.isEmpty {
            return .fail("failed: \(failures.joined(separator: "; ")) | also seen: \(seen)")
        }
        if !personParts.isEmpty {
            return .needsPerson(
                "checked by the agent: \(seen) | left for a person: \(personParts.joined(separator: "; "))"
            )
        }
        return .pass(seen)
    }
}
