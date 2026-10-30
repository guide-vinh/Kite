import CoreKit
import Foundation

/// `FileOperating` that records every call and touches no disk. Creates and renames return the URL they would
/// produce (`directory + name`, `parent + newName`); `setFailure(_:)` makes every call throw instead.
actor FakeFileOperator: FileOperating {
    enum Call: Equatable {
        case createFile(name: String, directory: URL, root: URL)
        case createFolder(name: String, directory: URL, root: URL)
        case rename(item: URL, newName: String, root: URL)
        case moveToTrash(item: URL, root: URL)
    }

    private(set) var calls: [Call] = []
    private var failure: FileSystemError?

    func setFailure(_ error: FileSystemError?) {
        failure = error
    }

    func createFile(named name: String, in directory: URL, root: URL) async throws(FileSystemError) -> URL {
        try record(.createFile(name: name, directory: directory, root: root))
        return directory.appending(path: name, directoryHint: .notDirectory)
    }

    func createFolder(named name: String, in directory: URL, root: URL) async throws(FileSystemError) -> URL {
        try record(.createFolder(name: name, directory: directory, root: root))
        return directory.appending(path: name, directoryHint: .isDirectory)
    }

    func rename(_ item: URL, to newName: String, root: URL) async throws(FileSystemError) -> URL {
        try record(.rename(item: item, newName: newName, root: root))
        return item.deletingLastPathComponent().appending(path: newName, directoryHint: .notDirectory)
    }

    @discardableResult
    func moveToTrash(_ item: URL, root: URL) async throws(FileSystemError) -> URL? {
        try record(.moveToTrash(item: item, root: root))
        return nil
    }

    private func record(_ call: Call) throws(FileSystemError) {
        calls.append(call)
        if let failure {
            throw failure
        }
    }
}
