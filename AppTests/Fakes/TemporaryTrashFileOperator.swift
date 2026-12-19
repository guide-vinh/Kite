import CoreKit
import Foundation

/// The file operator of real-repository tests: creates and renames go to `base`, a move to the Trash moves the file
/// into
/// a temp "trash" folder of its own. No test reaches the real Trash through it. It keeps the protocol's containment: an
/// item outside `root` is refused.
actor TemporaryTrashFileOperator: FileOperating {
    private let base: any FileOperating
    let trash: URL
    private(set) var trashed: [URL] = []

    init(base: any FileOperating) {
        self.base = base
        trash = FileManager.default.temporaryDirectory
            .appending(path: "kite-fake-trash-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    func createFile(named name: String, in directory: URL, root: URL) async throws(FileSystemError) -> URL {
        try await base.createFile(named: name, in: directory, root: root)
    }

    func createFolder(named name: String, in directory: URL, root: URL) async throws(FileSystemError) -> URL {
        try await base.createFolder(named: name, in: directory, root: root)
    }

    func rename(_ item: URL, to newName: String, root: URL) async throws(FileSystemError) -> URL {
        try await base.rename(item, to: newName, root: root)
    }

    @discardableResult
    func moveToTrash(_ item: URL, root: URL) async throws(FileSystemError) -> URL? {
        guard item.path(percentEncoded: false).hasPrefix(root.path(percentEncoded: false)) else {
            throw .outsideProject(item)
        }
        let destination = trash.appending(path: UUID().uuidString, directoryHint: .isDirectory)
            .appending(path: item.lastPathComponent, directoryHint: .notDirectory)
        do {
            try FileManager.default.createDirectory(
                at: destination.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try FileManager.default.moveItem(at: item, to: destination)
        } catch {
            throw .notFound(item)
        }
        trashed.append(item)
        return destination
    }

    @discardableResult
    func moveItem(_ item: URL, to destination: URL, root: URL) async throws(FileSystemError) -> URL {
        try await base.moveItem(item, to: destination, root: root)
    }

    /// What the fake trash holds: the file names.
    func contents() -> [String] {
        let files = FileManager.default.enumerator(at: trash, includingPropertiesForKeys: nil)?.allObjects as? [URL]
        return (files ?? []).filter { !$0.hasDirectoryPath }.map(\.lastPathComponent).sorted()
    }

    nonisolated func remove() {
        do {
            if FileManager.default.fileExists(atPath: trash.path(percentEncoded: false)) {
                try FileManager.default.removeItem(at: trash)
            }
        } catch {
            return // A leftover temp folder must not fail the test.
        }
    }
}
