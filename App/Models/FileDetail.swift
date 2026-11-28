import CoreKit
import Foundation
import UniformTypeIdentifiers

/// The main area's details of the selected file, already formatted for display (locale-aware).
struct FileDetail: Sendable, Equatable {
    let name: String
    /// The full path with the home directory shown as `~`.
    let path: String
    /// "Folder" for folders; the system's description of the file type otherwise ("Swift Source", "YAML
    /// document", …); `nil` when the system knows no description. The card shows it for folders only (`rows`).
    let kind: String?
    /// `nil` for folders.
    let size: String?
    /// Relative to the clock for today and yesterday ("Today at 10:42"); `nil` when the file system reports no
    /// modification date.
    let modified: String?
    let isDirectory: Bool
    /// The Get Info icon: the item's own icon for folders, packages and links, its type's icon otherwise.
    let icon: FileIconSource

    /// - Parameters:
    ///   - home: the user's home directory, abbreviated to `~` in `path`.
    ///   - now: the clock `modified` is relative to ("Today at 10:42").
    init(
        info: FileInfo,
        locale: Locale = .autoupdatingCurrent,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        now: Date = .now,
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        name = info.url.lastPathComponent
        path = HomeAbbreviatedPath.text(
            for: info.url.path(percentEncoded: false),
            home: home.path(percentEncoded: false)
        )
        isDirectory = info.isDirectory
        icon = .detailItem(
            url: info.url, isDirectory: info.isDirectory, isPackage: info.isPackage, isSymlink: info.isSymlink
        )
        kind = Self.kind(of: info)
        size = info.isDirectory ? nil : info.size.formatted(.byteCount(style: .file).locale(locale))
        modified = info.modificationDate.map {
            ModifiedDateText.text(for: $0, now: now, locale: locale, timeZone: timeZone)
        }
    }

    /// The Get Info card's rows, as the Kite Sky design: files show Size and Modified; folders show Kind and
    /// Modified. A value that is not known is left out.
    var rows: [FileDetailRow] {
        let candidates: [(FileDetailRow.Key, String?)] = isDirectory
            ? [(.kind, kind), (.modified, modified)]
            : [(.size, size), (.modified, modified)]
        return candidates.compactMap { key, value in
            value.map { FileDetailRow(key: key, value: $0) }
        }
    }

    private static func kind(of info: FileInfo) -> String? {
        if info.isDirectory {
            return String(localized: "detail.folder", table: "Workspace")
        }
        let fileExtension = info.url.pathExtension
        guard !fileExtension.isEmpty else {
            return nil
        }
        // process-language: a file kind, not an error
        return UTType(filenameExtension: fileExtension)?.localizedDescription
    }
}
