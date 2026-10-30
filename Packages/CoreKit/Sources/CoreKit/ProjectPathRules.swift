import Foundation

/// Rules about project-relative paths shared by the file index and Find in Files. Pure.
public enum ProjectPathRules {
    /// The repository metadata folder; never indexed or searched.
    public static let gitDirectoryName = ".git"
    /// Names starting with this are hidden (unless the hidden toggle is on).
    public static let hiddenPrefix = "."
    public static let separator: Character = "/"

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
