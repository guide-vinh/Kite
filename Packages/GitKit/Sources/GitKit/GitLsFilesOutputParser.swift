import CoreKit

/// Parses `git ls-files -z -t --cached --deleted --others` output. Pure.
///
/// Each entry is `<tag> <path>` terminated by NUL (`-z`: paths are never quoted). `--cached` lists every index entry
/// (tag `H`, or `S`/`M`/... for special states) and `--deleted` lists tracked files missing from the worktree again
/// with tag `R`, so a file present in the worktree is one listed with a tag other than `R` and never with `R`.
/// Untracked files carry `?`. An untracked nested repository (a folder with its own `.git`, not a submodule) is listed
/// by `--others` as ONE entry with a trailing `/`: it is a directory, not a file.
enum GitLsFilesOutputParser {
    static let terminator: UInt8 = 0
    static let tagSeparator = UInt8(ascii: " ")
    static let removedTag = UInt8(ascii: "R")
    /// Tag byte plus the space.
    static let tagLength = 2
    static let directorySuffix = "/"

    /// The files present in the worktree (each once, order unspecified) and the directories listed as one entry.
    static func presentEntries(_ bytes: [UInt8]) throws(GitError) -> GitLsFilesListing {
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
        var listing = GitLsFilesListing()
        for path in listed.subtracting(removed) {
            guard path.hasSuffix(directorySuffix) else {
                listing.files.insert(path)
                continue
            }
            let directory = String(path.dropLast(directorySuffix.count))
            if !directory.isEmpty {
                listing.directories.insert(directory)
            }
        }
        return listing
    }
}
