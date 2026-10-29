import CoreKit
import Foundation

/// Where a repository is and which operation is in progress, as found by `RepositoryProbe`.
struct RepositoryLocation: Sendable, Equatable {
    let root: URL
    let operation: GitOperation
}
