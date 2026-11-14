import Foundation

/// The file work of `FileCommandHistoryStore` (FR-TERM-20): reading one history file, writing it atomically with
/// owner-only permissions, deleting it, and keeping at most a number of files in the folder. Never reads outside the
/// folder; never logs contents.
struct CommandHistoryDisk {
    static let folderPermissions: Int16 = 0o700
    static let filePermissions: Int16 = 0o600
    /// The prefix of a file being written; renamed over the real name once complete.
    private static let partialPrefix = ".partial-"

    /// What a history file held.
    enum ReadResult: Equatable {
        /// No file yet: an empty history.
        case missing
        case file(CommandHistoryFile)
        /// A file that exists but cannot be read or decoded, or is from a newer format.
        case unreadable
    }

    let folder: URL
    private let manager = FileManager.default

    func url(ofFile name: String) -> URL {
        folder.appending(path: name, directoryHint: .notDirectory)
    }

    func read(_ name: String) -> ReadResult {
        let file = url(ofFile: name)
        guard manager.fileExists(atPath: file.path(percentEncoded: false)) else {
            return .missing
        }
        guard let data = try? Data(contentsOf: file), // Unreadable for any reason: reported as unreadable.
              let decoded = try? JSONDecoder().decode(CommandHistoryFile.self, from: data), // Damaged: unreadable.
              decoded.version <= CommandHistoryFile.currentVersion
        else {
            return .unreadable
        }
        return .file(decoded)
    }

    /// Writes `file` as `name`: a 0600 file next to it first, then renamed over it, so a reader never sees half a
    /// file. The folder is created (0700) when missing.
    func write(_ file: CommandHistoryFile, as name: String) throws {
        try prepareFolder()
        let data = try JSONEncoder().encode(file)
        let partial = url(ofFile: Self.partialPrefix + name).path(percentEncoded: false)
        guard manager.createFile(atPath: partial, contents: data, attributes: [
            .posixPermissions: Self.filePermissions,
        ]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try setPermissions(Self.filePermissions, ofPath: partial)
        guard rename(partial, url(ofFile: name).path(percentEncoded: false)) == 0 else {
            try? manager.removeItem(atPath: partial) // Best effort: a leftover partial file is never read.
            throw CocoaError(.fileWriteUnknown)
        }
    }

    /// Deletes `name`; nothing when it does not exist.
    func delete(_ name: String) throws {
        let path = url(ofFile: name).path(percentEncoded: false)
        guard manager.fileExists(atPath: path) else {
            return
        }
        try manager.removeItem(atPath: path)
    }

    /// Removes the least recently written history files beyond `limit`, never one of `keeping`.
    func prune(toAtMost limit: Int, keeping: Set<String>) throws {
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        let files = try manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)
            .filter { $0.pathExtension == CommandHistoryFile.fileExtension && !$0.lastPathComponent.hasPrefix(".") }
        guard files.count > limit else {
            return
        }
        let dated = files.map { file in
            // A file whose date cannot be read counts as the oldest.
            (file, (try? file.resourceValues(forKeys: Set(keys)))?.contentModificationDate ?? .distantPast)
        }
        let removable = dated.filter { !keeping.contains($0.0.lastPathComponent) }.sorted { $0.1 < $1.1 }
        for (file, _) in removable.prefix(files.count - limit) {
            try manager.removeItem(at: file)
        }
    }

    private func prepareFolder() throws {
        try manager.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: Self.folderPermissions]
        )
        try setPermissions(Self.folderPermissions, ofPath: folder.path(percentEncoded: false))
    }

    private func setPermissions(_ permissions: Int16, ofPath path: String) throws {
        let current = try (manager.attributesOfItem(atPath: path)[.posixPermissions] as? NSNumber)?.int16Value
        if current != permissions {
            try manager.setAttributes([.posixPermissions: permissions], ofItemAtPath: path)
        }
    }
}
