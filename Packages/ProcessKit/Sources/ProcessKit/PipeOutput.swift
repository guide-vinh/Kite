import Foundation

/// What `PipeDrain` read from one pipe.
struct PipeOutput: Sendable, Equatable {
    let data: Data
    /// The read limit was reached: `data` holds exactly the limit's number of bytes and reading stopped there.
    let reachedLimit: Bool
}
