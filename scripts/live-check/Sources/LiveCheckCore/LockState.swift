import Foundation

/// What `LockOwnerCheck` found.
public enum LockState: Sendable, Equatable {
    case held
    /// No `build/heavy.lock/owner` file.
    case noLock
    case ownedByOther(String)
    /// The requested owner is empty.
    case emptyOwner
}
