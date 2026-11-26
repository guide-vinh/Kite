import Foundation

/// One live check: stable id, English title, the expected behaviour (steps and what must be seen), whether it can be
/// scripted, the parts of an otherwise automated check that only a person can verify (reported, never faked), and an
/// optional precondition: a path (relative to the main checkout) that must exist, else the check is reported as
/// "needs a person" with `missingPrerequisite`'s reason.
public struct CheckDefinition: Sendable, Equatable {
    public let id: String
    public let title: String
    public let expected: String
    public let requirement: CheckRequirement
    public let manualParts: [String]
    public let prerequisite: CheckPrerequisite?
    /// Upper bound of one run of this check (`Timing.checkTimeout`, or longer for a soak).
    public let timeout: Duration

    public init(
        id: String,
        title: String,
        expected: String,
        requirement: CheckRequirement = .automated,
        manualParts: [String] = [],
        prerequisite: CheckPrerequisite? = nil,
        timeout: Duration = Timing.checkTimeout
    ) {
        self.id = id
        self.title = title
        self.expected = expected
        self.requirement = requirement
        self.manualParts = manualParts
        self.prerequisite = prerequisite
        self.timeout = timeout
    }

    /// The requirement once the prerequisite is known: a missing prerequisite turns it into `.needsPerson`.
    public func effectiveRequirement(prerequisiteExists: (String) -> Bool) -> CheckRequirement {
        if let prerequisite, !prerequisiteExists(prerequisite.relativePath) {
            return .needsPerson(prerequisite.missingReason)
        }
        return requirement
    }
}
