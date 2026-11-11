import Foundation

/// Whether a file lies inside the project folder, by standardized path components (pure: `.` and `..` resolved
/// lexically, so `/a/bc` is not inside `/a/b` and `docs/../../x` leaves the project). The Markdown preview's images
/// and file links are checked again with symbolic links resolved (`containsResolvingLinks`, off the main actor).
enum PreviewPathContainment {
    static func contains(_ url: URL, in project: URL) -> Bool {
        let root = project.standardizedFileURL.pathComponents
        let item = url.standardizedFileURL.pathComponents
        return url.isFileURL && item.count > root.count && item.starts(with: root)
    }

    /// Whether `url`'s real path (symbolic links resolved) lies inside the project's real path. Reads the file
    /// system: call it off the main actor.
    static func containsResolvingLinks(_ url: URL, in project: URL) -> Bool {
        contains(url.resolvingSymlinksInPath(), in: project.resolvingSymlinksInPath())
    }

    /// `path` (a link or image destination without a scheme, percent-decoded) as a file URL: relative to the
    /// document's folder, or to the project folder when it starts with `/` (as GitHub reads repository links).
    static func resolve(_ path: String, document: URL, project: URL) -> URL {
        let base = path.hasPrefix("/") ? project : document.deletingLastPathComponent()
        let relative = path.drop { $0 == "/" }
        return base.appending(path: String(relative), directoryHint: .notDirectory).standardizedFileURL
    }
}
