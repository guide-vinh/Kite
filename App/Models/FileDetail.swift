import Foundation

/// The main area's details of the selected file, already formatted for display (locale-aware).
struct FileDetail: Sendable, Equatable {
    let name: String
    let path: String
    /// `nil` for folders.
    let size: String?
    /// `nil` when the file system reports no modification date.
    let modified: String?
    let isDirectory: Bool

    init(info: FileInfo, locale: Locale = .autoupdatingCurrent) {
        name = info.url.lastPathComponent
        path = info.url.path(percentEncoded: false)
        isDirectory = info.isDirectory
        size = info.isDirectory ? nil : info.size.formatted(.byteCount(style: .file).locale(locale))
        modified = info.modificationDate?.formatted(
            Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)
        )
    }
}
