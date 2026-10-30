import CoreKit
import FileSystemKit
import Foundation
import Testing

/// Runs against real temporary directories: `<temp>/project` is the root, `<temp>/sibling` lies outside it.
/// Trash calls go to a `TrashRecorder` except in `realTrashMovesTheItemAndTheTestRemovesIt`.
struct FileManagerFileOperatorTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    private struct Sandbox {
        let directory: TemporaryDirectory
        let root: URL
        let sibling: URL

        init() throws {
            directory = try TemporaryDirectory()
            root = try directory.makeDirectory("project")
            sibling = try directory.makeDirectory("sibling")
        }

        func path(_ relative: String) -> String {
            directory.url.appending(path: relative).path(percentEncoded: false)
        }

        func contents(of relative: String) throws -> String {
            try String(contentsOfFile: path(relative), encoding: .utf8)
        }

        func exists(_ relative: String) -> Bool {
            var attributes = stat()
            return lstat(path(relative), &attributes) == 0
        }

        func names(in relative: String) throws -> Set<String> {
            try Set(FileManager.default.contentsOfDirectory(atPath: path(relative)))
        }
    }

    private func makeOperator(_ recorder: TrashRecorder = TrashRecorder()) -> FileManagerFileOperator {
        FileManagerFileOperator(loggerFactory: loggerFactory, trash: recorder.trash)
    }

    // MARK: Create

    @Test func createsAnEmptyFileAndAFolder() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let fileURL = try await makeOperator().createFile(named: "notes ü.txt", in: box.root, root: box.root)
        let folderURL = try await makeOperator().createFolder(named: "Thư mục 🚀", in: box.root, root: box.root)
        #expect(fileURL == box.root.appending(path: "notes ü.txt"))
        #expect(try box.contents(of: "project/notes ü.txt").isEmpty)
        #expect(folderURL.lastPathComponent == "Thư mục 🚀")
        var isDirectory: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: box.path("project/Thư mục 🚀"), isDirectory: &isDirectory))
        #expect(isDirectory.boolValue)
    }

    @Test func createsInsideASubfolder() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let src = try box.directory.makeDirectory("project/src")
        _ = try await makeOperator().createFile(named: ".env", in: src, root: box.root)
        #expect(box.exists("project/src/.env"))
    }

    @Test func createFileOverAnExistingFileIsNameTakenAndKeepsItsContent() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        try box.directory.makeFile("project/a.txt", contents: "keep me")
        let existing = box.root.appending(path: "a.txt", directoryHint: .notDirectory)
        await #expect(throws: FileSystemError.nameTaken(existing)) {
            try await makeOperator().createFile(named: "a.txt", in: box.root, root: box.root)
        }
        #expect(try box.contents(of: "project/a.txt") == "keep me")
    }

    @Test func createFolderOverAnExistingItemIsNameTaken() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        try box.directory.makeFile("project/taken", contents: "keep me")
        let existing = box.root.appending(path: "taken", directoryHint: .isDirectory)
        await #expect(throws: FileSystemError.nameTaken(existing)) {
            try await makeOperator().createFolder(named: "taken", in: box.root, root: box.root)
        }
        #expect(try box.contents(of: "project/taken") == "keep me")
    }

    @Test(arguments: ["", "  ", ".", "..", "a/b", "a:b"])
    func invalidNameCreatesNothing(name: String) async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        await #expect(throws: FileSystemError.invalidName(name)) {
            try await makeOperator().createFile(named: name, in: box.root, root: box.root)
        }
        await #expect(throws: FileSystemError.invalidName(name)) {
            try await makeOperator().createFolder(named: name, in: box.root, root: box.root)
        }
        #expect(try box.names(in: "project").isEmpty)
    }

    // MARK: Rename

    @Test func renamesAFileKeepingItsContent() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let file = try box.directory.makeFile("project/old.txt", contents: "data")
        let renamed = try await makeOperator().rename(file, to: "new name.txt", root: box.root)
        #expect(renamed.lastPathComponent == "new name.txt")
        #expect(renamed.deletingLastPathComponent().standardizedFileURL == box.root.standardizedFileURL)
        #expect(try box.names(in: "project") == ["new name.txt"])
        #expect(try box.contents(of: "project/new name.txt") == "data")
    }

    @Test func renamesAFolder() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let folder = try box.directory.makeDirectory("project/src")
        try box.directory.makeFile("project/src/main.swift", contents: "x")
        let renamed = try await makeOperator().rename(folder, to: "Sources", root: box.root)
        #expect(renamed.lastPathComponent == "Sources")
        #expect(try box.names(in: "project") == ["Sources"])
        #expect(try box.names(in: "project/Sources") == ["main.swift"])
    }

    @Test func renameOntoAnExistingItemIsNameTakenAndChangesNothing() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let source = try box.directory.makeFile("project/a.txt", contents: "a")
        try box.directory.makeFile("project/b.txt", contents: "b")
        let target = box.root.appending(path: "b.txt", directoryHint: .notDirectory)
        await #expect(throws: FileSystemError.nameTaken(target)) {
            try await makeOperator().rename(source, to: "b.txt", root: box.root)
        }
        #expect(try box.contents(of: "project/a.txt") == "a")
        #expect(try box.contents(of: "project/b.txt") == "b")
    }

    @Test func caseOnlyRenameSucceeds() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let source = try box.directory.makeFile("project/a.txt", contents: "a")
        let renamed = try await makeOperator().rename(source, to: "A.txt", root: box.root)
        #expect(renamed.lastPathComponent == "A.txt")
        #expect(try box.names(in: "project") == ["A.txt"])
        #expect(try box.contents(of: "project/A.txt") == "a")
    }

    @Test func sameNameRenameIsANoOp() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let source = try box.directory.makeFile("project/a.txt", contents: "a")
        let renamed = try await makeOperator().rename(source, to: "a.txt", root: box.root)
        #expect(renamed == source)
        #expect(try box.contents(of: "project/a.txt") == "a")
    }

    @Test func renamingASymlinkRenamesTheLinkNotItsTarget() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        try box.directory.makeFile("project/target.txt", contents: "t")
        let link = try box.directory.makeSymlink("project/link", destination: "target.txt")
        _ = try await makeOperator().rename(link, to: "renamed-link", root: box.root)
        #expect(try box.names(in: "project") == ["target.txt", "renamed-link"])
        let destination = try FileManager.default.destinationOfSymbolicLink(atPath: box.path("project/renamed-link"))
        #expect(destination == "target.txt")
    }

    @Test func renameWithAnInvalidNameChangesNothing() async throws {
        let box = try Sandbox()
        defer { box.directory.remove() }
        let source = try box.directory.makeFile("project/a.txt", contents: "a")
        await #expect(throws: FileSystemError.invalidName("../escaped.txt")) {
            try await makeOperator().rename(source, to: "../escaped.txt", root: box.root)
        }
        #expect(try box.names(in: "project") == ["a.txt"])
    }
}
