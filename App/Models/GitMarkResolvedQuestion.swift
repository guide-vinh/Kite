import CoreKit

/// "Mark resolved anyway?" (review B-m7): Mark resolved on files that still hold conflict regions asks first, from the
/// diff header's chip and from a Changes row alike. One rule, decided against the files on disk at the click.
struct GitMarkResolvedQuestion: Sendable, Equatable {
    /// The files to mark when the user confirms.
    let paths: [GitRepositoryPath]
    /// The conflict regions left in them, together.
    let remaining: Int
}
