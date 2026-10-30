import CoreKit

/// The pathspecs of Find in Files' `git grep`, so git never opens a file Kite must not read (NFR-SEC-03) and never
/// searches a file the user's globs reject. Pure.
///
/// Excludes: built from `ProjectPathRules`: each sensitive name pattern is excluded as a path component anywhere
/// (`**/<pattern>`) and as a folder with everything inside it (`**/<pattern>/**`); with hidden files off the same is
/// done for `.*`. `glob` magic makes `*` stop at `/` (one component, like the rule's `fnmatch` on components) and
/// `**/` match any number of folders, including none; `icase` matches the rule's case-insensitive comparison.
///
/// Globs (`globs(_:)`): git receives what `GlobFilter` accepts or a superset of it; `GlobFilter` stays the source of
/// truth and filters the output again. No `icase`: `GlobFilter` is case-sensitive, and pathspecs are too, even with
/// `core.ignorecase`.
/// - include without `/` (file name) → `:(glob)**/<p>`: the last component matches `<p>`, exactly like `fnmatch`
///   on the name (`*` and `?` match a leading `.` in both).
/// - include with `/` → `:()<p>`, default mode: `*` crosses `/` like `fnmatch(…, 0)`; git also matches a folder
///   prefix, a superset. Not passed when it starts with `/` or has a `..` component (git fails: outside the
///   repository); `:()` keeps a leading `:` literal.
/// - exclude without `/` → `:(exclude,glob)**/<p>`: excludes only files whose name matches, not folders' contents.
/// - exclude with `/` → not passed: git's folder-prefix matching would exclude more than `GlobFilter`.
/// A pattern is passed only when both matchers are known to agree on it: ASCII only (no Unicode normalisation or
/// multi-byte `?`), no `\` (escapes differ at the end of a pattern), and every `[` opens a plain set (`[abc]`,
/// `[!abc]` of letters, digits, `.` and `_`; no ranges or classes, whose edge cases differ). Includes are a union, so
/// one include that cannot be passed means none is (git must not drop a file `GlobFilter` accepts).
/// Pathspecs are relative to the folder git runs in (the project root), like the paths the rule sees.
enum GitGrepPathspecs {
    static let excludeMagic = ":(exclude,glob,icase)"
    static let anyFolders = "**/"
    static let everythingInside = "/**"
    static let hiddenNamePattern = ProjectPathRules.hiddenPrefix + "*"
    static let includeNameMagic = ":(glob)"
    static let includePathMagic = ":()"
    static let excludeNameMagic = ":(exclude,glob)"
    static let separator: Character = "/"
    static let parentComponent = ".."
    static let escape: Character = "\\"
    static let setOpen: Character = "["
    static let setClose: Character = "]"
    static let setNegation: Character = "!"
    static let plainSetPunctuation: Set<Character> = [".", "_"]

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

    /// The pathspecs for `filter`'s includes and excludes (see the type's comment for the mapping).
    static func globs(_ filter: GlobFilter) -> [String] {
        let includes = filter.includes.map(include)
        let passedIncludes = includes.contains(nil) ? [] : includes.compactMap(\.self)
        return passedIncludes + filter.excludes.compactMap(exclude)
    }

    private static func include(_ pattern: String) -> String? {
        guard isPassable(pattern) else { return nil }
        guard pattern.contains(separator) else { return includeNameMagic + anyFolders + pattern }
        let components = pattern.split(separator: separator, omittingEmptySubsequences: false)
        guard pattern.first != separator, !components.contains(Substring(parentComponent)) else { return nil }
        return includePathMagic + pattern
    }

    private static func exclude(_ pattern: String) -> String? {
        guard isPassable(pattern), !pattern.contains(separator) else { return nil }
        return excludeNameMagic + anyFolders + pattern
    }

    /// Whether git and `fnmatch(…, 0)` are known to agree on `pattern` (see the type's comment).
    static func isPassable(_ pattern: String) -> Bool {
        guard pattern.allSatisfy(\.isASCII), !pattern.contains(escape) else { return false }
        var characters = pattern[...]
        while let open = characters.firstIndex(of: setOpen) {
            var rest = characters[characters.index(after: open)...]
            if rest.first == setNegation {
                rest = rest.dropFirst()
            }
            guard let close = rest.firstIndex(of: setClose), close > rest.startIndex,
                  rest[..<close].allSatisfy(isPlainSetMember)
            else { return false }
            characters = rest[rest.index(after: close)...]
        }
        // A stray `]` outside a set is a literal in both.
        return true
    }

    private static func isPlainSetMember(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || plainSetPunctuation.contains(character)
    }
}
