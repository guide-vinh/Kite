import Foundation

/// The editor's path bar (breadcrumb): where the active tab's file is, as crumbs from the project to the file, e.g.
/// "Kite › Packages › EditorKit › Sources › WordCounter.swift". Pure: built from URLs, never reads the disk.
enum Breadcrumb {
    /// One crumb: a folder name, or the file's name for the last one.
    struct Segment: Sendable, Equatable {
        let title: String
        /// The last crumb (the file): drawn in `Label`, medium weight; the others in `SecondaryLabel`.
        let isLast: Bool
    }

    /// The crumbs of `file`: the project's name, then each folder below the project root, then the file name. A file
    /// outside the project (not expected; tabs open project files) shows its whole path from the volume root.
    static func segments(for file: URL, projectRoot: URL, projectName: String) -> [Segment] {
        let fileParts = components(of: file)
        let rootParts = components(of: projectRoot)
        let titles: [String] = if fileParts.count >= rootParts.count,
                                  Array(fileParts.prefix(rootParts.count)) == rootParts
        {
            [projectName] + fileParts.dropFirst(rootParts.count)
        } else {
            fileParts
        }
        return titles.enumerated().map { index, title in
            Segment(title: title, isLast: index == titles.count - 1)
        }
    }

    /// The path's components without the leading "/" (`..` and `.` resolved).
    private static func components(of url: URL) -> [String] {
        url.standardizedFileURL.pathComponents.filter { $0 != "/" }
    }
}
