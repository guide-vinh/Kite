import Foundation

/// Counts of the V1 checks.
public extension Limits {
    /// V1.switch8 / V1.perf: fixtures `projects/p1`…`projects/p8`.
    static let v1ProjectCount = 8
    /// V1.perf: terminal tabs open while memory is measured (8 first tabs + 12 more).
    static let v1TerminalTabCount = 20
    /// V1.perf: launches measured.
    static let v1LaunchRuns = 3
    /// V1.switch8: switches measured per method.
    static let v1SwitchesPerMethod = 4
    /// V1.restore: projects open when the copy quits.
    static let v1RestoreProjectCount = 3
}
