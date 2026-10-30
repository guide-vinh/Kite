import Foundation

/// Rules about project-relative paths shared by the file index and Find in Files. Pure.
public enum ProjectPathRules {
    /// The repository metadata folder; never indexed or searched.
    public static let gitDirectoryName = ".git"
    /// Names starting with this are hidden (unless the hidden toggle is on).
    public static let hiddenPrefix = "."
    public static let separator: Character = "/"
    /// `fnmatch(3)` patterns (matched case-insensitively against each path component) of files and folders whose
    /// contents may hold secrets: dotenv files (`.env`, `.env.local`, `prod.env`), SSH keys (anything inside a `.ssh`
    /// folder) and keychains. Content search never reads them, whatever its toggles (CLAUDE.md §6, NFR-SEC-03); the
    /// editor is the only place that reads one, when the user opens it.
    public static let sensitiveNamePatterns = [".env", ".env.*", "*.env", ".ssh", "*.keychain", "*.keychain-db"]

    /// `true` when a component of `path` (relative or absolute) matches one of `sensitiveNamePatterns`, ignoring case:
    /// the item is such a file or lies inside such a folder.
    public static func isSensitive(_ path: String) -> Bool {
        path.split(separator: separator).contains { component in
            let name = String(component)
            return sensitiveNamePatterns.contains { fnmatch($0, name, FNM_CASEFOLD) == 0 }
        }
    }

    /// `true` when a component of `relativePath` starts with `.`.
    public static func isHidden(_ relativePath: String) -> Bool {
        relativePath.split(separator: separator).contains { $0.hasPrefix(hiddenPrefix) }
    }

    /// `true` when a component of `relativePath` is `.git`.
    public static func isInGitDirectory(_ relativePath: String) -> Bool {
        relativePath.split(separator: separator).contains { $0 == gitDirectoryName }
    }

    /// `url`'s path relative to `root` (`""` for the root itself), or `nil` when `url` is not inside `root`.
    /// Compares standardized file paths, so both must use the same spelling of symlinked folders.
    public static func relativePath(of url: URL, root: URL) -> String? {
        let rootPath = trimmed(root.standardizedFileURL.path(percentEncoded: false))
        let path = trimmed(url.standardizedFileURL.path(percentEncoded: false))
        if path == rootPath {
            return ""
        }
        let prefix = rootPath == "/" ? "/" : rootPath + "/"
        guard path.hasPrefix(prefix) else { return nil }
        return String(path.dropFirst(prefix.count))
    }

    private static func trimmed(_ path: String) -> String {
        var result = path
        while result.count > 1, result.hasSuffix("/") {
            result.removeLast()
        }
        return result
    }
}
