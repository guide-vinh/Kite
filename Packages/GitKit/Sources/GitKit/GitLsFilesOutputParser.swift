import CoreKit

/// Parses `git ls-files -z -t --cached --deleted --others` output. Pure.
///
/// Each entry is `<tag> <path>` terminated by NUL (`-z`: paths are never quoted). `--cached` lists every index entry
/// (tag `H`, or `S`/`M`/... for special states) and `--deleted` lists tracked files missing from the worktree again
/// with tag `R`, so a file present in the worktree is one listed with a tag other than `R` and never with `R`.
/// Untracked files carry `?`.
enum GitLsFilesOutputParser {
    static let terminator: UInt8 = 0
    static let tagSeparator = UInt8(ascii: " ")
    static let removedTag = UInt8(ascii: "R")
    /// Tag byte plus the space.
    static let tagLength = 2

    /// The paths of files present in the worktree (each once, order unspecified).
    static func presentFiles(_ bytes: [UInt8]) throws(GitError) -> Set<String> {
        var listed: Set<String> = []
        var removed: Set<String> = []
        for entry in try PorcelainV2Framing.entries(bytes) {
            guard entry.count > tagLength, entry[entry.startIndex + 1] == tagSeparator else {
                throw .parseFailed(detail: "ls-files entry without tag")
            }
            let path = try PorcelainV2Framing.string(entry.dropFirst(tagLength))
            if entry[entry.startIndex] == removedTag {
                removed.insert(path)
            } else {
                listed.insert(path)
            }
        }
        return listed.subtracting(removed)
    }
}
