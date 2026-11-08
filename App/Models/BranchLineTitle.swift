/// The part of the branch line's text that stands alone when "Detached at" or "No commits yet" has gone. Pure.
struct BranchLineTitle: Sendable, Equatable {
    /// The branch, the short hash, or the whole sentence.
    let name: String
    /// A branch name may truncate; a short hash never does, half a hash names nothing.
    let mayTruncate: Bool

    /// A branch name, or a line that is only a sentence.
    init(name: String) {
        self.name = name
        mayTruncate = true
    }

    /// A detached HEAD's short hash.
    init(hash: String) {
        name = hash
        mayTruncate = false
    }

    /// What a truncating name keeps at least: its first `Limits.branchNameMinimumCharacters` characters. A shorter name
    /// keeps its full length.
    var nameFloor: String {
        String(name.prefix(Limits.branchNameMinimumCharacters))
    }

    /// The shorter floor of `BranchLineFit.truncatedCompact`.
    var compactNameFloor: String {
        String(name.prefix(Limits.branchNameCompactMinimumCharacters))
    }
}
