import CoreKit

/// The exclude pathspecs of Find in Files' `git grep`, so git never opens a file Kite must not read (NFR-SEC-03).
/// Pure.
///
/// Built from `ProjectPathRules`: each sensitive name pattern is excluded as a path component anywhere
/// (`**/<pattern>`) and as a folder with everything inside it (`**/<pattern>/**`); with hidden files off the same is
/// done for `.*`. `glob` magic makes `*` stop at `/` (one component, like the rule's `fnmatch` on components) and
/// `**/` match any number of folders, including none; `icase` matches the rule's case-insensitive comparison.
/// Pathspecs are relative to the folder git runs in (the project root), like the paths the rule sees.
enum GitGrepPathspecs {
    static let excludeMagic = ":(exclude,glob,icase)"
    static let anyFolders = "**/"
    static let everythingInside = "/**"
    static let hiddenNamePattern = ProjectPathRules.hiddenPrefix + "*"

    /// Sensitive names always; hidden names unless `includeHidden`.
    static func excludes(includeHidden: Bool) -> [String] {
        var names = ProjectPathRules.sensitiveNamePatterns
        if !includeHidden {
            names.append(hiddenNamePattern)
        }
        return names.flatMap { name in
            [excludeMagic + anyFolders + name, excludeMagic + anyFolders + name + everythingInside]
        }
    }
}
