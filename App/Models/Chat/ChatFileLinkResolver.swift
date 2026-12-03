import Foundation
import TerminalKit

/// Decides which paths in a chat row are links (CHATVIEW, design §5): a path that names an existing regular file
/// inside the tab's working folder, relative to it or absolute, after `.` and `..` are resolved and with symbolic
/// links resolved (a link inside the folder to a file outside it is not a link, so its image is never decoded).
/// Anything else stays plain text. Pure apart from the injected `realPath` and `isFile` checks (the view model runs
/// them off the main actor).
struct ChatFileLinkResolver: Sendable {
    let workingFolder: URL
    /// The URL with every symbolic link resolved; `nil` when it is in, or linked into, an automounted folder or a
    /// link loop (such a path is never looked up, see `automountSafeRealPath`).
    let realPath: @Sendable (URL) -> URL?
    /// Whether a regular file exists at the URL.
    let isFile: @Sendable (URL) -> Bool

    init(
        workingFolder: URL,
        realPath: @escaping @Sendable (URL) -> URL? = Self.automountSafeRealPath,
        isFile: @escaping @Sendable (URL) -> Bool
    ) {
        self.workingFolder = workingFolder
        self.realPath = realPath
        self.isFile = isFile
    }

    func link(for text: String) -> ChatFileLink? {
        guard let reference = ChatPathReference(text) else {
            return nil
        }
        let expanded = reference.path
        let url = expanded.hasPrefix("/")
            ? URL(filePath: expanded, directoryHint: .notDirectory)
            : workingFolder.appending(path: expanded, directoryHint: .notDirectory)
        let file = url.standardizedFileURL
        let folder = workingFolder.standardizedFileURL
        guard Self.isInside(file, folder: folder), let real = realPath(file),
              Self.isInside(real, folder: realPath(folder) ?? folder), isFile(real)
        else {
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

    /// `url` with its symbolic links resolved by reading them, never by looking up a name in an automounted folder
    /// (`TerminalAutomountGuard`): a chat row's path is checked without a click, so it must not make the automounter
    /// contact a host. A missing component stays as written. Reads the file system: call it off the main actor.
    @Sendable static func automountSafeRealPath(_ url: URL) -> URL? {
        let path = url.path(percentEncoded: false)
        return TerminalAutomountGuard.localPath(path, roots: TerminalAutomountGuard.roots()).map {
            URL(filePath: $0, directoryHint: .notDirectory)
        }
    }
}
