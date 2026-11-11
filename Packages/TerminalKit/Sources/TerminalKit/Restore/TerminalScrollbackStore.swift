import CoreKit
import Foundation

/// The saved output of terminal tabs (brief 49 Peer 5, FR-TERM-25): `<uuid>.txt` files in one folder (the App passes
/// `Application Support/<bundle id>/Scrollback`). The folder is private (0700) and each file 0600. Only files named
/// `<uuid>.txt` are ever read or deleted; nothing outside the folder is touched. Each file starts with the time of
/// its save (`TerminalScrollbackFile`), read back for the restored tab's separator. File contents are never logged.
public actor TerminalScrollbackStore: TerminalScrollbackStoring {
    static let folderPermissions: Int16 = 0o700
    static let filePermissions: Int16 = 0o600
    static let fileExtension = "txt"
    /// Room for the header line (`TerminalScrollbackFile`) on top of `maxFileBytes`.
    static let maxHeaderBytes = 64

    private let folder: URL
    private let maxFileBytes: Int
    private let now: @Sendable () -> Date
    private var didRemoveOrphans = false

    /// - Parameters:
    ///   - folder: where the files are kept (created with its parents on the first save).
    ///   - maxFileBytes: a file whose text is larger than this is not read (it was not written by Kite): it is
    ///     deleted instead.
    ///   - now: the clock that dates each save (fixed in tests).
    public init(folder: URL, maxFileBytes: Int, now: @escaping @Sendable () -> Date = { Date() }) {
        self.folder = folder
        self.maxFileBytes = maxFileBytes
        self.now = now
    }

    public func save(_ text: String, id: UUID) throws(TerminalScrollbackError) {
        let manager = FileManager.default
        do {
            try manager.createDirectory(
                at: folder, withIntermediateDirectories: true,
                attributes: [.posixPermissions: Self.folderPermissions]
            )
            try setPermissions(Self.folderPermissions, of: folder, manager)
            let file = fileURL(for: id)
            try TerminalScrollbackFile.encode(text, savedAt: now()).write(to: file, options: .atomic)
            try setPermissions(Self.filePermissions, of: file, manager)
        } catch {
            throw .cannotWrite(folder: folder)
        }
    }

    public func take(id: UUID) throws(TerminalScrollbackError) -> TerminalSavedScrollback? {
        let file = fileURL(for: id)
        let manager = FileManager.default
        guard manager.fileExists(atPath: file.path(percentEncoded: false)) else {
            return nil
        }
        defer {
            // A file that cannot be deleted is no longer pointed to by any record: the next launch's
            // `removeOrphans` deletes it, so the failure changes nothing the user sees.
            try? manager.removeItem(at: file)
        }
        guard let size = fileSize(of: file, manager), size <= maxFileBytes + Self.maxHeaderBytes,
              let data = try? Data(contentsOf: file), // Unreadable reads as nil and is reported below.
              let saved = TerminalScrollbackFile.decode(data), saved.text.utf8.count <= maxFileBytes
        else {
            throw .cannotRead(folder: folder)
        }
        return saved
    }

    public func remove(ids: Set<UUID>) throws(TerminalScrollbackError) {
        let manager = FileManager.default
        var failed = false
        for id in ids {
            let file = fileURL(for: id)
            guard manager.fileExists(atPath: file.path(percentEncoded: false)) else {
                continue
            }
            do {
                try manager.removeItem(at: file)
            } catch {
                failed = true
            }
        }
        if failed {
            throw .cannotWrite(folder: folder)
        }
    }

    public func removeOrphans(keeping ids: Set<UUID>) throws(TerminalScrollbackError) {
        guard !didRemoveOrphans else {
            return
        }
        didRemoveOrphans = true
        let manager = FileManager.default
        guard manager.fileExists(atPath: folder.path(percentEncoded: false)) else {
            return // Nothing was ever saved.
        }
        let names: [String]
        do {
            names = try manager.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
        } catch {
            throw .cannotRead(folder: folder)
        }
        let orphans = Set(names.compactMap(Self.id(ofFileNamed:))).subtracting(ids)
        try remove(ids: orphans)
    }

    // MARK: Private

    private func fileURL(for id: UUID) -> URL {
        folder.appending(path: "\(id.uuidString).\(Self.fileExtension)", directoryHint: .notDirectory)
    }

    /// The id of a file named `<uuid>.txt`; `nil` for any other name (never touched).
    static func id(ofFileNamed name: String) -> UUID? {
        let suffix = ".\(fileExtension)"
        guard name.hasSuffix(suffix) else {
            return nil
        }
        return UUID(uuidString: String(name.dropLast(suffix.count)))
    }

    private func fileSize(of file: URL, _ manager: FileManager) -> Int? {
        // An unreadable size reads as nil: the file is then reported as unreadable.
        let attributes = try? manager.attributesOfItem(atPath: file.path(percentEncoded: false))
        return (attributes?[.size] as? NSNumber)?.intValue
    }

    private func setPermissions(_ permissions: Int16, of url: URL, _ manager: FileManager) throws {
        let path = url.path(percentEncoded: false)
        let current = try (manager.attributesOfItem(atPath: path)[.posixPermissions] as? NSNumber)?.int16Value
        if current != permissions {
            try manager.setAttributes([.posixPermissions: permissions], ofItemAtPath: path)
        }
    }
}
