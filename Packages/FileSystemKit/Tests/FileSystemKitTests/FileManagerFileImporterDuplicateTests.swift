import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// Duplicate (Finder's ⌘D, BASICS3 F18): a new item beside the others, also for an item in its own folder, under the
/// first free copy name. Runs against a real temporary directory; nothing goes to the Trash.
struct FileManagerFileImporterDuplicateTests {
    private let word = "copy"

    private func importer() -> FileManagerFileImporter {
        FileManagerFileImporter(loggerFactory: LoggerFactory(subsystem: "kite.tests")) { item in
            Issue.record("Duplicate must not trash \(item.lastPathComponent)")
            return item
        }
    }

    private func names(_ folder: URL) throws -> Set<String> {
        try Set(FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false)))
    }

    @Test func aFileInItsOwnFolderGetsCopyNamesInTurn() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let file = try directory.makeFile("project/two.txt", contents: "two")
        let first = try await importer().copy(file, into: root, root: root, policy: .duplicate(word: word))
        let second = try await importer().copy(file, into: root, root: root, policy: .duplicate(word: word))
        #expect(first.lastPathComponent == "two copy.txt")
        #expect(second.lastPathComponent == "two copy 2.txt")
        #expect(try names(root) == ["two.txt", "two copy.txt", "two copy 2.txt"])
        #expect(try String(contentsOf: second, encoding: .utf8) == "two")
    }

    @Test func aFolderIsDuplicatedWithItsContents() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let root = try directory.makeDirectory("project")
        let folder = try directory.makeDirectory("project/sub")
        try directory.makeFile("project/sub/in.txt", contents: "in")
        let copy = try await importer().copy(folder, into: root, root: root, policy: .duplicate(word: word))
        #expect(copy.lastPathComponent == "sub copy")
        #expect(try names(copy) == ["in.txt"])
        #expect(try names(folder) == ["in.txt"])
    }

    @Test(arguments: [
        ("a.txt", false, 1, "a copy.txt"),
        ("a.txt", false, 2, "a copy 2.txt"),
        (".env", false, 1, ".env copy"),
        ("v1.2", true, 3, "v1.2 copy 3"),
        ("x.tar.gz", false, 1, "x.tar copy.gz"),
    ])
    func duplicateNames(name: String, isFolder: Bool, number: Int, expected: String) {
        #expect(DuplicateName.candidate(name, word: word, number: number, isFolder: isFolder) == expected)
    }
}
