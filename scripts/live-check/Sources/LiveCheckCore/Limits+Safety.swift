import Foundation

/// Counts of the run's safety waits (brief LC2-p5).
public extension Limits {
    /// A check interrupted by a lock or a focus loss runs again from its start at most this often.
    static let maxCheckResumes = 2
    /// HARNESSSTUCK, hosted runner only (`FocusRecoveryPolicy`): a row that lost the front runs again once, after the
    /// copy was re-activated.
    static let hostedRowRetries = 1
    /// HARNESSSTUCK, hosted runner only: nobody to protect, so focus losses never abort the run; each costs its row.
    static let hostedMaxFocusLosses = Int.max
}
