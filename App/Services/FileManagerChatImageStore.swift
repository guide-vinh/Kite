import Foundation
import os

/// `ChatImageStoring` on the file system (CHATIMAGE): `<temp folder>/<bundle id>/ChatImages/<UUID>.<ext>`, the folder
/// readable by the user only. Off the main actor (an actor). File names and bytes are never logged.
actor FileManagerChatImageStore: ChatImageStoring {
    static let folderName = "ChatImages"

    let folder: URL
    private let retention: Duration
    private let now: @Sendable () -> Date
    private let logger: Logger

    init(
        folder: URL, retention: Duration = Timing.chatImageRetention, now: @escaping @Sendable () -> Date = Date.init,
        logger: Logger
    ) {
        self.folder = folder
        self.retention = retention
        self.now = now
        self.logger = logger
    }

    /// The app's folder for pasted images under the user's temp folder; named after the bundle id, so a renamed copy
    /// (the live check) has its own.
    static func folder(bundleID: String, temporaryDirectory: URL = FileManager.default.temporaryDirectory) -> URL {
        temporaryDirectory.appendingPathComponent(bundleID, isDirectory: true)
            .appendingPathComponent(folderName, isDirectory: true)
    }

    func save(_ data: Data, format: ChatImageFormat) async throws -> URL {
        removeExpired()
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: Self.folderPermissions]
        )
        let file = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(format.fileExtension)
        // A fresh UUID name, so nothing is overwritten (Foundation refuses `.withoutOverwriting` with `.atomic`).
        try data.write(to: file, options: .atomic)
        return file
    }

    func removeExpired() {
        let manager = FileManager.default
        guard manager.fileExists(atPath: folder.path) else {
            return
        }
        let cutoff = now().addingTimeInterval(-TimeInterval(retention.components.seconds))
        do {
            let files = try manager.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles
            )
            for file in files where Self.modified(file).map({ $0 < cutoff }) ?? true {
                try manager.removeItem(at: file)
            }
        } catch {
            // No detail: a file error's text names the file (the Chat's no-content logging rule).
            logger.error("Chat images: a cleanup of expired temp files failed")
        }
    }

    /// A file's last change; `nil` when unreadable (then it is removed: it cannot be told young).
    private static func modified(_ file: URL) -> Date? {
        // `try?`: an unreadable date counts as expired (nil), see above.
        try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    /// rwx for the user only.
    private static let folderPermissions = 0o700
}
