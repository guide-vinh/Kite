/// The pill in a diff's header.
enum DiffNote: Sendable, Equatable, Hashable {
    case binary
    case conflict
    case renamed(similarity: Int)
    case mode(old: String, new: String)
    case deleted
    case untracked
    /// A file's size (the large state).
    case size(Int64)
}
