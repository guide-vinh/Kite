import Foundation

/// Counts of the run's safety waits (brief LC2-p5).
public extension Limits {
    /// A check interrupted by a lock or a focus loss runs again from its start at most this often.
    static let maxCheckResumes = 2
}
