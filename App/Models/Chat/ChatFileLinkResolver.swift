import Foundation

/// Decides which paths in a chat row are links (CHATVIEW, design §5): a path that names an existing regular file
/// inside the tab's working folder, relative to it or absolute, after `.` and `..` are resolved. Anything else stays
/// plain text. Pure apart from the injected `isFile` check (the view model runs it off the main actor).
struct ChatFileLinkResolver: Sendable {
    let workingFolder: URL
    /// Whether a regular file exists at the URL.
    let isFile: @Sendable (URL) -> Bool

    func link(for text: String) -> ChatFileLink? {
        guard let reference = ChatPathReference(text) else {
            return nil
        }
        let expanded = reference.path
        let url = expanded.hasPrefix("/")
            ? URL(filePath: expanded, directoryHint: .notDirectory)
            : workingFolder.appending(path: expanded, directoryHint: .notDirectory)
        let file = url.standardizedFileURL
        guard Self.isInside(file, folder: workingFolder.standardizedFileURL), isFile(file) else {
            return nil
        }
        return ChatFileLink(url: file, line: reference.line)
    }

    /// Whether `file` lies strictly inside `folder` (compared by path components).
    static func isInside(_ file: URL, folder: URL) -> Bool {
        let folderParts = folder.pathComponents
        let fileParts = file.pathComponents
        return fileParts.count > folderParts.count && Array(fileParts.prefix(folderParts.count)) == folderParts
    }
}
