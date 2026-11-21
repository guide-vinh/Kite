import Foundation

/// The last bytes of a file. `startsAtBeginning` is true when they are the whole file, so the first line is whole.
struct AgentFileTail: Sendable, Equatable {
    let data: Data
    let startsAtBeginning: Bool
}
