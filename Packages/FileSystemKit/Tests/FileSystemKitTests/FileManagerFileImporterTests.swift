import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// Runs against real temporary directories: `<temp>/project` is the root, `<temp>/outside` holds what is dropped. The
/// Trash is the folder `<temp>/trash`.
struct FileManagerFileImporterTests {
    private struct Sandbox {
        let directory: TemporaryDirectory
        let root: URL
        let outside: URL
        let trash: URL

        init() throws {
            directory = try TemporaryDirectory()
            root = try directory.makeDirectory("project")
            outside = try directory.makeDirectory("outside")
            trash = try directory.makeDirectory("trash")
        }

        var importer: FileManagerFileImporter {
            let trash = trash
            return FileManagerFileImporter(loggerFactory: LoggerFactory(subsystem: "kite.tests")) { item in
                let destination = trash.appending(path: item.lastPathComponent)
                try FileManager.default.moveItem(at: item, to: destination)
                return destination
            }
        }

        func text(_ relative: String) throws -> String {
            try String(contentsOf: directory.url.appending(path: relative), encoding: .utf8)
        }

        func names(_ relative: String) throws -> Set<String> {
            let path = directory.url.appending(path: relative).path(percentEncoded: false)
            return try Set(FileManager.default.contentsOfDirectory(atPath: path))
        }
    }

    private func error(_ body: () async throws(FileSystemError) -> URL) async -> FileSystemError? {
        do throws(FileSystemError) {
            _ = try await body()
            return nil
        } catch {
            return error
        }
    }

    @Test func copiesAFileAndAFolderAndLeavesTheSource() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let file = try box.directory.makeFile("outside/ghi chú.txt", contents: "one")
        let pack = try box.directory.makeDirectory("outside/pack/inner")
        try box.directory.makeFile("outside/pack/inner/deep.txt", contents: "deep")
        let sub = try box.directory.makeDirectory("project/sub")

        let copied = try await box.importer.copy(file, into: box.root, root: box.root, policy: .refuse)
        let folder = try await box.importer.copy(
            pack.deletingLastPathComponent(), into: sub, root: box.root, policy: .refuse
        )
        #expect(copied.lastPathComponent == "ghi chú.txt" && !copied.hasDirectoryPath)
        #expect(folder.hasDirectoryPath, "the tree names folders with a trailing slash")
        #expect(try box.text("project/ghi chú.txt") == "one")
        #expect(try box.text("project/sub/pack/inner/deep.txt") == "deep")
        #expect(try box.text("outside/ghi chú.txt") == "one")
        #expect(try box.text("outside/pack/inner/deep.txt") == "deep")
    }

    @Test func aSymlinkIsCopiedAsALink() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let link = try box.directory.makeSymlink("outside/link", destination: "/usr")
        _ = try await box.importer.copy(link, into: box.root, root: box.root, policy: .refuse)
        let path = box.root.appending(path: "link").path(percentEncoded: false)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: path) == "/usr")
    }

    @Test(arguments: [true, false])
    func aTakenNameIsRefusedAndNothingChanges(existingIsFolder: Bool) async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let pack = try box.directory.makeDirectory("outside/pack")
        if existingIsFolder {
            try box.directory.makeDirectory("project/pack")
        } else {
            try box.directory.makeFile("project/pack", contents: "mine")
        }
        let failure = await error { () async throws(FileSystemError) in
            try await box.importer.copy(pack, into: box.root, root: box.root, policy: .refuse)
        }
        guard case .nameTaken = failure else {
            Issue.record("expected nameTaken, got \(String(describing: failure))")
            return
        }
        #expect(try box.names("project") == ["pack"])
        #expect(try box.names("trash").isEmpty)
    }

    @Test func replaceMovesTheOldItemToTheTrash() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let file = try box.directory.makeFile("outside/a.txt", contents: "new")
        try box.directory.makeFile("project/a.txt", contents: "old")
        _ = try await box.importer.copy(file, into: box.root, root: box.root, policy: .replace)
        #expect(try box.text("project/a.txt") == "new")
        #expect(try box.text("trash/a.txt") == "old")
        #expect(try box.text("outside/a.txt") == "new")
    }

    @Test func aFailedCopyDoesNotTouchTheItemItWouldReplace() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let file = try box.directory.makeFile("outside/a.txt", contents: "new")
        try box.directory.makeFile("project/a.txt", contents: "old")
        #expect(chmod(file.path(percentEncoded: false), 0) == 0)
        let failure = await error { () async throws(FileSystemError) in
            try await box.importer.copy(file, into: box.root, root: box.root, policy: .replace)
        }
        #expect(failure != nil)
        #expect(try box.text("project/a.txt") == "old")
        #expect(try box.names("trash").isEmpty)
    }

    @Test func aRefusedTrashKeepsTheOldItem() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let file = try box.directory.makeFile("outside/a.txt", contents: "new")
        try box.directory.makeFile("project/a.txt", contents: "old")
        let recorder = TrashRecorder(error: NSError(domain: "test", code: 7))
        let importer = FileManagerFileImporter(
            loggerFactory: LoggerFactory(subsystem: "kite.tests"), trash: recorder.trash
        )
        let failure = await error { () async throws(FileSystemError) in
            try await importer.copy(file, into: box.root, root: box.root, policy: .replace)
        }
        guard case .trashFailed(_, code: 7) = failure else {
            Issue.record("expected trashFailed, got \(String(describing: failure))")
            return
        }
        #expect(try box.text("project/a.txt") == "old")
    }

    @Test func keepBothTakesTheNextFreeName() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let file = try box.directory.makeFile("outside/a.txt", contents: "new")
        try box.directory.makeFile("project/a.txt", contents: "old")
        try box.directory.makeFile("project/a 2.txt", contents: "older")
        let copy = try await box.importer.copy(file, into: box.root, root: box.root, policy: .keepBoth)
        #expect(copy.lastPathComponent == "a 3.txt")
        #expect(try box.text("project/a 3.txt") == "new")
        #expect(try box.text("project/a.txt") == "old")
        #expect(try box.names("trash").isEmpty)
    }

    @Test(arguments: [("a.txt", false, "a 2.txt"), (".env", false, ".env 2"), ("v1.2", true, "v1.2 2"),
                      ("x.tar.gz", false, "x.tar 2.gz"), ("Makefile", false, "Makefile 2")])
    func keepBothNames(name: String, isFolder: Bool, expected: String) {
        #expect(KeepBothName.candidate(name, number: KeepBothName.firstNumber, isFolder: isFolder) == expected)
    }

    @Test(arguments: ["project/a", "project/a/b", "project/link"], [FileImportPolicy.refuse, .replace, .keepBoth])
    func aFolderIsNeverCopiedIntoItself(target: String, policy: FileImportPolicy) async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let source = try box.directory.makeDirectory("project/a")
        try box.directory.makeDirectory("project/a/b")
        try box.directory.makeSymlink("project/link", destination: "a/b")
        let folder = box.directory.url.appending(path: target, directoryHint: .isDirectory)
        let failure = await error { () async throws(FileSystemError) in
            try await box.importer.copy(source, into: folder, root: box.root, policy: policy)
        }
        guard case .copyIntoItself = failure else {
            Issue.record("expected copyIntoItself, got \(String(describing: failure))")
            return
        }
        #expect(try box.names("project/a") == ["b"])
        #expect(try box.names("project/a/b").isEmpty)
    }

    /// Replace would trash the source itself, or a folder that holds it.
    @Test(arguments: [FileImportPolicy.refuse, .replace, .keepBoth])
    func anItemDroppedOnItsOwnFolderStays(policy: FileImportPolicy) async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let file = try box.directory.makeFile("project/a.txt", contents: "mine")
        let failure = await error { () async throws(FileSystemError) in
            try await box.importer.copy(file, into: box.root, root: box.root, policy: policy)
        }
        guard case .alreadyInFolder = failure else {
            Issue.record("expected alreadyInFolder, got \(String(describing: failure))")
            return
        }
        #expect(try box.names("project") == ["a.txt"])
    }

    @Test func replaceNeverTrashesAFolderHoldingTheSource() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        try box.directory.makeDirectory("project/a")
        let inner = try box.directory.makeFile("project/a/a", contents: "inner")
        let failure = await error { () async throws(FileSystemError) in
            try await box.importer.copy(inner, into: box.root, root: box.root, policy: .replace)
        }
        guard case .replacesSource = failure else {
            Issue.record("expected replacesSource, got \(String(describing: failure))")
            return
        }
        #expect(try box.text("project/a/a") == "inner")
        #expect(try box.names("trash").isEmpty)
    }

    @Test func aFolderOutsideTheProjectIsRefused() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let file = try box.directory.makeFile("outside/a.txt")
        let other = try box.directory.makeDirectory("project-other")
        let failure = await error { () async throws(FileSystemError) in
            try await box.importer.copy(file, into: other, root: box.root, policy: .refuse)
        }
        #expect(failure == .outsideProject(other))
    }

    @Test func aMissingSourceIsNotFound() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let failure = await error { () async throws(FileSystemError) in
            try await box.importer.copy(
                box.outside.appending(path: "gone.txt"), into: box.root, root: box.root, policy: .refuse
            )
        }
        guard case .notFound = failure else {
            Issue.record("expected notFound, got \(String(describing: failure))")
            return
        }
    }
}
