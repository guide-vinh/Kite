import Foundation

/// Bounds of `ax-smoke` (LC8).
public extension Limits {
    /// Fresh launches of one smoke when `--launches` is not given (the LC8 proof: 5 of 5).
    static let axSmokeLaunches = 5
    /// Most launches one smoke takes.
    static let axSmokeMaxLaunches = 20
    /// Deepest level searched for the project window's `projectSlot.host`.
    static let axSmokeHostDepth = 10
}
