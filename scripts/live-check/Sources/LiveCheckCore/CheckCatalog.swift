import Foundation

/// Every live check, in run order: the V1 checks (Lead, LC1), then A–Z translated from the user's
/// `build/live-check/kiem-tra.sh` (fixture names of this
/// harness: `in-sync`, `ahead`, `editor-sample`, `stripes.png`, `open-later/one|two`, `third`, `bin/kite-stand-in`),
/// then steps 7 and 8 of the step 42 report, then the nine steps of the step 43 report (43.1–43.9). Ids are stable;
/// later Peers adjust texts and requirements.
public struct CheckCatalog: Sendable {
    public let checks: [CheckDefinition]

    public init() {
        checks = Self.v1Checks + Self.appAndTerminalChecks + Self.windowChecks + Self.editorChecks
            + Self.stepFortyTwoChecks + Self.stepFortyThreeChecks + Self.lcTwoAIChecks
            + Self.lc2TerminalChecks + Self.termTabChecks + Self.dragTabsChecks + Self.auditChecks
            + Self.liveFreeChecks + Self.updateRelaunchChecks + Self.auditBasicChecks + Self.idleWindowChecks
            + Self.splitChecks + Self.audit3Checks
    }

    public var ids: [String] {
        checks.map(\.id)
    }

    public func check(id: String) -> CheckDefinition? {
        checks.first { $0.id == id }
    }

    /// The checks named in `ids`, in catalog order; unknown ids are returned separately so the caller can refuse them.
    public func selection(_ requested: [String]) -> (checks: [CheckDefinition], unknown: [String]) {
        let known = Set(ids)
        let unknown = requested.filter { !known.contains($0) }
        let wanted = Set(requested)
        return (checks.filter { wanted.contains($0.id) }, unknown)
    }
}
