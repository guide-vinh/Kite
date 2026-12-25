import Foundation

/// Repository-relative paths for the URLs a caller passed, keyed back to the caller's original URLs.
///
/// Symlinks are resolved in the root (once) and in each path's PARENT directory only, never in the path's
/// last component: a symlinked file keeps its own name. This also makes `/var/...` and `/private/var/...`
/// forms of the same location compare equal. The root itself and paths outside it are dropped.
/// The paths are precomposed (NFC), as git on macOS stores them: `resolvingSymlinksInPath()` gives them decomposed, and
/// git compares bytes, so it would not find a tracked file or a submodule with an accent in its folder's name.
struct RepositoryRelativePaths: Sendable {
    static let componentSeparator = "/"

    /// Unique relative paths, in first-seen input order.
    private(set) var relativePaths: [String] = []
    /// Relative path → every original URL that maps to it (two spellings of one file map to one path).
    private(set) var originals: [String: [URL]] = [:]

    init(_ paths: [URL], repositoryRoot: URL) {
        let rootComponents = repositoryRoot.standardizedFileURL.resolvingSymlinksInPath().pathComponents
        for url in paths {
            guard let relative = Self.relativePath(of: url, rootComponents: rootComponents) else { continue }
            if originals[relative] == nil {
                relativePaths.append(relative)
            }
            originals[relative, default: []].append(url)
        }
    }

    private static func relativePath(of url: URL, rootComponents: [String]) -> String? {
        let standardized = url.standardizedFileURL
        let name = standardized.lastPathComponent
        guard !name.isEmpty, name != componentSeparator else { return nil }
        let parentComponents = standardized.deletingLastPathComponent().resolvingSymlinksInPath().pathComponents
        guard parentComponents.starts(with: rootComponents) else { return nil }
        let inside = parentComponents.dropFirst(rootComponents.count) + [name]
        return inside.joined(separator: componentSeparator).precomposedStringWithCanonicalMapping
    }
}
