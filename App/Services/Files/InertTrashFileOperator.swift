import CoreKit
import Foundation

/// `FileOperating` for the hosted test app (`AppEnvironment` under test): creates, renames and moves go through, a
/// move to the Trash refuses, so no hosted test can reach the real Trash through the composition root.
struct InertTrashFileOperator: FileOperating {
    let base: any FileOperating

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
    func moveToTrash(_ item: URL, root _: URL) async throws(FileSystemError) -> URL? {
        throw .permissionDenied(item)
    }

    @discardableResult
    func moveItem(_ item: URL, to destination: URL, root: URL) async throws(FileSystemError) -> URL {
        try await base.moveItem(item, to: destination, root: root)
    }
}
