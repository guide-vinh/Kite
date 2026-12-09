/// Where a file tree's remembered expansion stands (`FileTreeViewModel+Expansion`): whether the folders of the last
/// run were brought back (nothing is written before, so the first listing does not wipe them), and the folders last
/// written (an unchanged expansion is not written again).
struct TreeExpansionMemory: Sendable, Equatable {
    var hasRestored = false
    var written: [String]?
}
