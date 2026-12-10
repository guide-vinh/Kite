import CoreKit

/// The search services every workspace gets from the composition root (`AppEnvironment`); the git-backed ones are in
/// `GitServices` (they need the resolved shell environment).
struct SearchServices: Sendable {
    /// Find in Files in a folder that is not a git repository (the FileManager walk).
    let folderSearch: any ContentSearching
    /// Builds a workspace's Quick Open index. The argument is the `git ls-files` enumerator once git is available
    /// (`nil` without git): the index then uses it inside a repository with the .gitignore toggle on, and the
    /// folder walk otherwise.
    let makeFileIndex: @Sendable ((any ProjectFileEnumerating)?) -> any FileIndexing
    /// Matching lines Find in Files keeps per search ("Showing first N results" beyond it).
    let findResultLimit: Int

    init(
        folderSearch: any ContentSearching,
        findResultLimit: Int = Limits.findInFilesResultLimit,
        makeFileIndex: @escaping @Sendable ((any ProjectFileEnumerating)?) -> any FileIndexing
    ) {
        self.folderSearch = folderSearch
        self.findResultLimit = findResultLimit
        self.makeFileIndex = makeFileIndex
    }
}
