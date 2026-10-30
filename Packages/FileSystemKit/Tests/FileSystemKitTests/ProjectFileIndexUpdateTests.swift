import CoreKit
import FileSystemKit
import Foundation
import Testing

/// `ProjectFileIndex` with the real folder walk: rebuild, options and incremental updates.
struct ProjectFileIndexUpdateTests {
    private static let loggerFactory = LoggerFactory(subsystem: "FileSystemKitTests")

    private func makeIndex() -> ProjectFileIndex {
        ProjectFileIndex(
            gitEnumerator: nil,
            walkEnumerator: FileManagerProjectEnumerator(loggerFactory: Self.loggerFactory),
            loggerFactory: Self.loggerFactory
        )
    }

    /// Every indexed path (a query that matches nothing is useless here, so search each candidate's own name).
    private func allPaths(_ index: ProjectFileIndex, expected: Set<String>) async -> Set<String> {
        var found: Set<String> = []
        for path in expected {
            let hits = await index.search(path, limit: 1000).map(\.entry.relativePath)
            if hits.contains(path) {
                found.insert(path)
            }
        }
        return found
    }

    private func event(_ directories: [URL], rescan: Bool = false) -> FileChangeEvent {
        FileChangeEvent(directories: Set(directories), gitMetadataChanged: false, requiresRescan: rescan)
    }

    private func makeTree(_ temp: TemporaryDirectory) throws {
        try temp.makeDirectory("src/sub")
        try temp.makeDirectory(".hidden")
        try temp.makeDirectory(".git/objects")
        try temp.makeFile("src/a.swift")
        try temp.makeFile("src/sub/b.swift")
        try temp.makeFile(".hidden/secret.txt")
        try temp.makeFile(".git/HEAD")
        try temp.makeFile("tệp mới.md")
    }

    @Test func rebuildIndexesFilesAndFoldersWithoutHiddenOrGit() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try makeTree(temp)
        let index = makeIndex()

        try await index.rebuild(root: temp.url, options: FileIndexOptions())

        #expect(await index.count == 5)
        let folders = await index.search("sub", limit: 10).filter(\.entry.isDirectory).map(\.entry.relativePath)
        #expect(folders == ["src/sub"])
        #expect(await index.search("secret", limit: 10).isEmpty)
        #expect(await index.search("HEAD", limit: 10).isEmpty)
        #expect(await index.search("tệp", limit: 10).map(\.entry.relativePath) == ["tệp mới.md"])
    }

    @Test func includeHiddenIndexesDotEntriesButNeverGit() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try makeTree(temp)
        let index = makeIndex()

        try await index.rebuild(root: temp.url, options: FileIndexOptions(includeHidden: true))

        #expect(await index.count == 7)
        #expect(await index.search("secret", limit: 10).map(\.entry.relativePath) == [".hidden/secret.txt"])
        #expect(await index.search("HEAD", limit: 10).isEmpty)
    }

    @Test func addAndDeleteUnderASubdirectory() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try makeTree(temp)
        let index = makeIndex()
        try await index.rebuild(root: temp.url, options: FileIndexOptions())

        try temp.makeFile("src/sub/c.swift")
        try FileManager.default.removeItem(at: temp.url.appending(path: "src/sub/b.swift"))
        try await index.apply(event([temp.url.appending(path: "src/sub", directoryHint: .isDirectory)]))

        let expected: Set = ["src", "src/a.swift", "src/sub", "src/sub/c.swift", "tệp mới.md"]
        #expect(await allPaths(index, expected: expected.union(["src/sub/b.swift"])) == expected)
        #expect(await index.count == 5)
    }

    @Test func renameOfAFolderReplacesItsSubtree() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try makeTree(temp)
        let index = makeIndex()
        try await index.rebuild(root: temp.url, options: FileIndexOptions())

        try FileManager.default.moveItem(
            at: temp.url.appending(path: "src/sub"),
            to: temp.url.appending(path: "src/moved")
        )
        try await index.apply(event([temp.url.appending(path: "src", directoryHint: .isDirectory)]))

        let expected: Set = ["src", "src/a.swift", "src/moved", "src/moved/b.swift", "tệp mới.md"]
        #expect(await allPaths(index, expected: expected.union(["src/sub", "src/sub/b.swift"])) == expected)
        #expect(await index.count == 5)
    }

    @Test func deletedFolderIsRemovedWithItsSubtree() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try makeTree(temp)
        let index = makeIndex()
        try await index.rebuild(root: temp.url, options: FileIndexOptions())

        try FileManager.default.removeItem(at: temp.url.appending(path: "src/sub"))
        try await index.apply(event([temp.url.appending(path: "src/sub", directoryHint: .isDirectory)]))

        #expect(await index.count == 3)
        #expect(await index.search("sub", limit: 10).isEmpty)
    }

    @Test func newFolderEventAddsTheFolderAndItsFiles() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try makeTree(temp)
        let index = makeIndex()
        try await index.rebuild(root: temp.url, options: FileIndexOptions())

        try temp.makeDirectory("src/new/deep")
        try temp.makeFile("src/new/deep/n.txt")
        try await index.apply(event([
            temp.url.appending(path: "src/new", directoryHint: .isDirectory),
            temp.url.appending(path: "src/new/deep", directoryHint: .isDirectory),
        ]))

        #expect(await index.count == 8)
        #expect(await index.search("n.txt", limit: 10).first?.entry.relativePath == "src/new/deep/n.txt")
    }

    @Test func requiresRescanAndRootEventRebuildEverything() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try makeTree(temp)
        let index = makeIndex()
        try await index.rebuild(root: temp.url, options: FileIndexOptions())

        try temp.makeFile("top.txt")
        try await index.apply(event([], rescan: true))
        #expect(await index.count == 6)

        try temp.makeFile("top2.txt")
        try await index.apply(event([temp.url]))
        #expect(await index.count == 7)
    }

    @Test func eventsForHiddenOrOutsideFoldersAreIgnored() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try makeTree(temp)
        let index = makeIndex()
        try await index.rebuild(root: temp.url, options: FileIndexOptions())

        try temp.makeFile(".hidden/more.txt")
        try await index.apply(event([
            temp.url.appending(path: ".hidden", directoryHint: .isDirectory),
            temp.url.appending(path: ".git", directoryHint: .isDirectory),
            temp.url.deletingLastPathComponent(),
        ]))

        #expect(await index.count == 5)
    }

    @Test func applyBeforeRebuildDoesNothing() async throws {
        let index = makeIndex()
        try await index.apply(event([FileManager.default.temporaryDirectory], rescan: true))
        #expect(await index.count == 0)
    }
}
