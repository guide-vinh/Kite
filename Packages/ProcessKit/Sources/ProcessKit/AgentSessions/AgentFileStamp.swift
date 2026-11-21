import Foundation

/// A file's size and modification date: the reader's caches re-read a file only when this changes (step 52).
struct AgentFileStamp: Sendable, Equatable {
    let size: Int
    let modified: Date
}
