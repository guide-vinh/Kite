import Foundation

/// What a drop on the Welcome window opens: the first file URL among the dropped items (anything else, e.g. a web
/// link, is ignored). Whether it is a folder is decided by the open-folder path (`FolderValidating`), which reports a
/// readable error for a file or a missing item. Pure (`FolderDropTests`).
enum FolderDrop {
    static func candidate(from urls: [URL]) -> URL? {
        urls.first(where: \.isFileURL)
    }
}
