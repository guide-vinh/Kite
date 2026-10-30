import Foundation

/// The path texts "Copy Path" and "Copy Relative Path" write. Pure: paths are compared by components after
/// `standardizedFileURL`; the disk is never read.
enum ProjectRelativePath {
    private static let separator = "/"

    /// Relative to the project root, `/`-separated, no leading `./`; `nil` when `url` is the root itself or lies
    /// outside it.
    static func text(of url: URL, root: URL) -> String? {
        let rootComponents = root.standardizedFileURL.pathComponents
        let components = url.standardizedFileURL.pathComponents
        guard components.count > rootComponents.count, components.starts(with: rootComponents) else {
            return nil
        }
        return components.dropFirst(rootComponents.count).joined(separator: separator)
    }

    /// The absolute path without a trailing `/` (as Finder's Copy as Pathname writes it).
    static func absoluteText(of url: URL) -> String {
        var path = url.standardizedFileURL.path(percentEncoded: false)
        while path.count > 1, path.hasSuffix(separator) {
            path.removeLast()
        }
        return path
    }
}
