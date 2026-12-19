import CoreKit
import Foundation

/// `FileOperating` that records every call and touches no disk. A move to the Trash returns `/.Trash/<name>`; creates
/// and renames return the URL they would produce (`directory + name`, `parent + newName`); `setFailure(_:)` makes
/// every call throw instead.
actor FakeFileOperator: FileOperating {
    enum Call: Equatable {
        case createFile(name: String, directory: URL, root: URL)
        case createFolder(name: String, directory: URL, root: URL)
        case rename(item: URL, newName: String, root: URL)
        case moveToTrash(item: URL, root: URL)
        case moveItem(item: URL, destination: URL, root: URL)
    }

    /// Where the fake Trash puts a trashed item: `/.Trash/<name>`.
    static let trashFolder = URL(filePath: "/.Trash", directoryHint: .isDirectory)

    private(set) var calls: [Call] = []
    private var failure: FileSystemError?
    /// Destinations taken since the item was trashed: `moveItem` to one throws `.nameTaken` (the service's refusal).
    private var takenDestinations: Set<URL> = []

    func setTaken(_ destinations: Set<URL>) {
        takenDestinations = destinations
    }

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
        return Self.trashFolder.appending(path: item.lastPathComponent, directoryHint: .notDirectory)
    }

    @discardableResult
    func moveItem(_ item: URL, to destination: URL, root: URL) async throws(FileSystemError) -> URL {
        try record(.moveItem(item: item, destination: destination, root: root))
        if takenDestinations.contains(destination) {
            throw .nameTaken(destination)
        }
        return destination
    }

    private func record(_ call: Call) throws(FileSystemError) {
        calls.append(call)
        if let failure {
            throw failure
        }
    }
}
