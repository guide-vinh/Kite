/// What Find in Files looks for and where.
public struct ContentSearchQuery: Sendable, Equatable, Hashable {
    /// The text or regular expression. An empty pattern finds nothing.
    public var pattern: String
    public var isCaseSensitive: Bool
    /// Matches only where the pattern is a whole word (not preceded or followed by a letter, combining mark, digit or
    /// `_`).
    public var isWholeWord: Bool
    /// `pattern` is a regular expression: POSIX extended (`git grep -E`) in a repository, ICU
    /// (`NSRegularExpression`) in a folder that is not one. Otherwise it is a fixed string.
    public var isRegex: Bool
    /// `fnmatch(3)` patterns; when non-empty a file must match one of them. A pattern without `/` is matched against
    /// the file name, one with `/` against the relative path.
    public var includeGlobs: [String]
    /// `fnmatch(3)` patterns (same rule as `includeGlobs`); a matching file is skipped.
    public var excludeGlobs: [String]
    /// Also search files git ignores (the tree's .gitignore toggle is off).
    public var includeIgnored: Bool
    /// Also search files with a path component starting with `.`. `.git` is never searched, and neither are the
    /// secrets of `ProjectPathRules.isSensitive` (`.env*`, `.ssh/**`, keychains), whatever this says.
    public var includeHidden: Bool

    public init(
        pattern: String,
        isCaseSensitive: Bool = false,
        isWholeWord: Bool = false,
        isRegex: Bool = false,
        includeGlobs: [String] = [],
        excludeGlobs: [String] = [],
        includeIgnored: Bool = false,
        includeHidden: Bool = false
    ) {
        self.pattern = pattern
        self.isCaseSensitive = isCaseSensitive
        self.isWholeWord = isWholeWord
        self.isRegex = isRegex
        self.includeGlobs = includeGlobs
        self.excludeGlobs = excludeGlobs
        self.includeIgnored = includeIgnored
        self.includeHidden = includeHidden
    }
}
