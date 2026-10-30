import CoreKit
import Foundation

/// One Quick Open result: a file or folder of the project, shown as its name and its folder (both project-relative),
/// with the matched characters of each as UTF-16 ranges. Pure.
struct QuickOpenRow: Identifiable, Equatable, Sendable {
    private static let separator: Character = "/"

    /// Path relative to the project root (`/`-separated); also the row's identity.
    let relativePath: String
    let isDirectory: Bool
    let url: URL
    /// The last path component.
    let name: String
    /// The path of the containing folder relative to the root; empty for an item at the root.
    let folder: String
    /// Matched characters in `name`, as UTF-16 ranges.
    let nameHighlights: [Range<Int>]
    /// Matched characters in `folder`, as UTF-16 ranges.
    let folderHighlights: [Range<Int>]

    var id: String {
        relativePath
    }

    /// A row for an index match: the match's UTF-16 offsets into `relativePath` are split between folder and name
    /// (the `/` between them is never highlighted).
    init(match: FuzzyMatch, root: URL) {
        let path = match.entry.relativePath
        let slash = path.lastIndex(of: Self.separator)
        let folder = slash.map { String(path[..<$0]) } ?? ""
        let name = slash.map { String(path[path.index(after: $0)...]) } ?? path
        let nameStart = slash.map { path.utf16.distance(from: path.startIndex, to: $0) + 1 } ?? 0
        let folderOffsets = match.matchedOffsets.filter { $0 < nameStart - 1 }
        let nameOffsets = match.matchedOffsets.filter { $0 >= nameStart }.map { $0 - nameStart }
        self.init(
            relativePath: path, isDirectory: match.entry.isDirectory, root: root, name: name, folder: folder,
            nameHighlights: HighlightedText.ranges(fromOffsets: nameOffsets),
            folderHighlights: HighlightedText.ranges(fromOffsets: folderOffsets)
        )
    }

    /// A row without highlights for an open editor tab's file (Quick Open with an empty query). A file outside the
    /// project shows its absolute folder.
    init(file url: URL, root: URL) {
        let relative = ProjectRelativePath.text(of: url, root: root)
        let path = relative ?? ProjectRelativePath.absoluteText(of: url)
        let folder = relative.map { ($0 as NSString).deletingLastPathComponent }
            ?? url.deletingLastPathComponent().path(percentEncoded: false)
        self.init(
            relativePath: path, isDirectory: false, url: url, name: url.lastPathComponent, folder: folder,
            nameHighlights: [], folderHighlights: []
        )
    }

    private init(
        relativePath: String,
        isDirectory: Bool,
        root: URL,
        name: String,
        folder: String,
        nameHighlights: [Range<Int>],
        folderHighlights: [Range<Int>]
    ) {
        let url = root.appending(path: relativePath, directoryHint: isDirectory ? .isDirectory : .notDirectory)
        self.init(
            relativePath: relativePath, isDirectory: isDirectory, url: url, name: name, folder: folder,
            nameHighlights: nameHighlights, folderHighlights: folderHighlights
        )
    }

    private init(
        relativePath: String,
        isDirectory: Bool,
        url: URL,
        name: String,
        folder: String,
        nameHighlights: [Range<Int>],
        folderHighlights: [Range<Int>]
    ) {
        self.relativePath = relativePath
        self.isDirectory = isDirectory
        self.url = url
        self.name = name
        self.folder = folder
        self.nameHighlights = nameHighlights
        self.folderHighlights = folderHighlights
    }
}
