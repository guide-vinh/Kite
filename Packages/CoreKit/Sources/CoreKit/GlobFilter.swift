import Darwin

/// The include/exclude glob rule of Find in Files. Pure.
///
/// Each pattern is matched with `fnmatch(3)` (no flags, so `*` also matches `/`). A pattern without `/` is matched
/// against the file name, one with `/` against the whole relative path. Blank patterns are ignored.
public struct GlobFilter: Sendable, Equatable {
    private static let separator: Character = "/"

    public let includes: [String]
    public let excludes: [String]

    public init(includes: [String], excludes: [String]) {
        self.includes = Self.cleaned(includes)
        self.excludes = Self.cleaned(excludes)
    }

    /// `true` when nothing is filtered.
    public var isEmpty: Bool {
        includes.isEmpty && excludes.isEmpty
    }

    /// Whether the file at `relativePath` is searched.
    public func accepts(_ relativePath: String) -> Bool {
        if !includes.isEmpty, !includes.contains(where: { Self.matches($0, relativePath) }) {
            return false
        }
        return !excludes.contains { Self.matches($0, relativePath) }
    }

    static func matches(_ pattern: String, _ relativePath: String) -> Bool {
        let subject: Substring = if pattern.contains(separator) {
            Substring(relativePath)
        } else {
            relativePath.split(separator: separator).last ?? Substring(relativePath)
        }
        return fnmatch(pattern, String(subject), 0) == 0
    }

    private static func cleaned(_ patterns: [String]) -> [String] {
        patterns.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}
