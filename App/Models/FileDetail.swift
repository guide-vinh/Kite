import CoreKit
import Foundation
import UniformTypeIdentifiers

/// The main area's details of the selected file, already formatted for display (locale-aware).
struct FileDetail: Sendable, Equatable {
    let name: String
    /// The full path with the home directory shown as `~`.
    let path: String
    /// "Folder" for folders; the system's description of the file type otherwise ("Swift Source", "YAML
    /// document", …); `nil` when the system knows no description.
    let kind: String?
    /// `nil` for folders.
    let size: String?
    /// `nil` when the file system reports no modification date.
    let modified: String?
    let isDirectory: Bool
    /// The Get Info icon: the item's own icon for folders, packages and links, its type's icon otherwise.
    let icon: FileIconSource

    /// - Parameter home: the user's home directory, abbreviated to `~` in `path`.
    init(
        info: FileInfo,
        locale: Locale = .autoupdatingCurrent,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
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
        modified = info.modificationDate?.formatted(
            Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)
        )
    }

    private static func kind(of info: FileInfo) -> String? {
        if info.isDirectory {
            return String(localized: "detail.folder", table: "Workspace")
        }
        let fileExtension = info.url.pathExtension
        guard !fileExtension.isEmpty else {
            return nil
        }
        return UTType(filenameExtension: fileExtension)?.localizedDescription
    }
}
