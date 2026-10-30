import CoreKit
import FileSystemKit
import Foundation
import Testing

/// Containment and Trash rules of `FileManagerFileOperator` over real temporary directories:
/// `<temp>/project` is the root; `<temp>/project-other` and `<temp>/sibling` lie outside it.
struct FileOperatorContainmentTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    private func makeOperator(_ recorder: TrashRecorder) -> FileManagerFileOperator {
        FileManagerFileOperator(loggerFactory: loggerFactory, trash: recorder.trash)
    }

    private func names(in url: URL) throws -> Set<String> {
        try Set(FileManager.default.contentsOfDirectory(atPath: url.path(percentEncoded: false)))
    }

    @Test func creatingInASiblingFolderIsOutsideProject() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let sibling = try directory.makeDirectory("sibling")
        await #expect(throws: FileSystemError.outsideProject(sibling)) {
            try await makeOperator(TrashRecorder()).createFile(named: "x.txt", in: sibling, root: root)
        }
        #expect(try names(in: sibling).isEmpty)
    }

    /// `/a/project-other` starts with the string `/a/project` but is not inside it (components compared).
    @Test func aFolderSharingTheRootsNamePrefixIsOutsideProject() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let other = try directory.makeDirectory("project-other")
        await #expect(throws: FileSystemError.outsideProject(other)) {
            try await makeOperator(TrashRecorder()).createFolder(named: "x", in: other, root: root)
        }
        #expect(try names(in: other).isEmpty)
    }

    @Test func dotDotPathOutOfTheRootIsOutsideProject() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let sibling = try directory.makeDirectory("sibling")
        let escaping = root.appending(path: "../sibling", directoryHint: .isDirectory)
        await #expect(throws: FileSystemError.outsideProject(escaping)) {
            try await makeOperator(TrashRecorder()).createFile(named: "x.txt", in: escaping, root: root)
        }
        #expect(try names(in: sibling).isEmpty)
    }

    @Test func symlinkedFolderPointingOutsideIsOutsideProject() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let sibling = try directory.makeDirectory("sibling")
        try directory.makeFile("sibling/inner.txt", contents: "i")
        let link = try directory.makeSymlink("project/escape", destination: sibling.path(percentEncoded: false))
        let recorder = TrashRecorder()
        let fileOperator = makeOperator(recorder)
        await #expect(throws: FileSystemError.outsideProject(link)) {
            try await fileOperator.createFile(named: "x.txt", in: link, root: root)
        }
        let inner = link.appending(path: "inner.txt")
        await #expect(throws: FileSystemError.outsideProject(inner)) {
            try await fileOperator.rename(inner, to: "moved.txt", root: root)
        }
        await #expect(throws: FileSystemError.outsideProject(inner)) {
            try await fileOperator.moveToTrash(inner, root: root)
        }
        #expect(try names(in: sibling) == ["inner.txt"])
        #expect(recorder.trashedItems.isEmpty)
    }

    @Test func renamingOrTrashingTheRootIsRefused() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let recorder = TrashRecorder()
        let fileOperator = makeOperator(recorder)
        await #expect(throws: FileSystemError.projectRootNotModifiable(root)) {
            try await fileOperator.rename(root, to: "renamed", root: root)
        }
        await #expect(throws: FileSystemError.projectRootNotModifiable(root)) {
            try await fileOperator.moveToTrash(root, root: root)
        }
        #expect(try names(in: directory.url) == ["project"])
        #expect(recorder.trashedItems.isEmpty)
    }

    @Test func trashingASymlinkedItemInsideTheRootIsAllowed() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        try directory.makeDirectory("sibling")
        let link = try directory.makeSymlink("project/escape", destination: "../sibling")
        let recorder = TrashRecorder()
        try await makeOperator(recorder).moveToTrash(link, root: root)
        #expect(recorder.trashedItems == [link])
    }

    @Test func trashCallsTheTrasherWithTheItemAndNeverDeletes() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let file = try directory.makeFile("project/a.txt", contents: "a")
        let recorder = TrashRecorder()
        let result = try await makeOperator(recorder).moveToTrash(file, root: root)
        #expect(result == nil)
        #expect(recorder.trashedItems == [file])
        #expect(try names(in: root) == ["a.txt"]) // The fake trashed nothing; the operator deleted nothing.
    }

    @Test func trashFailureIsTrashFailedWithItsCode() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let file = try directory.makeFile("project/a.txt", contents: "a")
        let recorder = TrashRecorder(error: NSError(domain: NSCocoaErrorDomain, code: NSFeatureUnsupportedError))
        await #expect(throws: FileSystemError.trashFailed(file, code: NSFeatureUnsupportedError)) {
            try await makeOperator(recorder).moveToTrash(file, root: root)
        }
        #expect(try names(in: root) == ["a.txt"])
    }

    /// The ONE test that uses the real Trash. It removes the trashed copy through `resultingItemURL`, so nothing is
    /// left in the user's Trash.
    @Test func realTrashMovesTheItemAndTheTestRemovesIt() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let file = try directory.makeFile("project/kite-trash-test-\(UUID().uuidString).txt", contents: "t")
        let fileOperator = FileManagerFileOperator(loggerFactory: loggerFactory)
        let trashed = try await fileOperator.moveToTrash(file, root: root)
        defer {
            if let trashed {
                // Cleanup of the test's own trashed copy; a failure must not mask the test result.
                try? FileManager.default.removeItem(at: trashed)
            }
        }
        let trashedURL = try #require(trashed)
        #expect(try names(in: root).isEmpty)
        #expect(FileManager.default.fileExists(atPath: trashedURL.path(percentEncoded: false)))
    }
}
