import CoreKit
import FileSystemKit
import Foundation
import Testing

struct FileManagerProjectEnumeratorTests {
    private let enumerator = FileManagerProjectEnumerator(loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"))

    private func entries(_ directory: URL, root: URL, hidden: Bool = false) async throws -> Set<IndexedEntry> {
        try await Set(enumerator.entries(
            under: directory,
            root: root,
            options: FileIndexOptions(includeHidden: hidden)
        ))
    }

    private func file(_ path: String) -> IndexedEntry {
        IndexedEntry(relativePath: path, isDirectory: false)
    }

    private func folder(_ path: String) -> IndexedEntry {
        IndexedEntry(relativePath: path, isDirectory: true)
    }

    @Test func listsRecursivelyWithUnusualNamesAndSkipsGit() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeDirectory("a b/c")
        try temp.makeDirectory(".git/refs")
        try temp.makeFile("a b/c/tệp\nmới.txt")
        try temp.makeFile(".git/HEAD")
        try temp.makeFile(".env")

        #expect(try await entries(temp.url, root: temp.url) == [
            folder("a b"), folder("a b/c"), file("a b/c/tệp\nmới.txt"),
        ])
        #expect(try await entries(temp.url, root: temp.url, hidden: true) == [
            folder("a b"), folder("a b/c"), file("a b/c/tệp\nmới.txt"), file(".env"),
        ])
    }

    @Test func subdirectoryEntriesAreRelativeToRoot() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeDirectory("x/y")
        try temp.makeFile("x/y/z.txt")
        try temp.makeFile("top.txt")

        let below = temp.url.appending(path: "x", directoryHint: .isDirectory)
        #expect(try await entries(below, root: temp.url) == [folder("x/y"), file("x/y/z.txt")])
    }

    @Test func symlinkIsListedButNotFollowed() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeDirectory("real")
        try temp.makeFile("real/inner.txt")
        try temp.makeSymlink("link", destination: temp.url.appending(path: "real").path(percentEncoded: false))
        try temp.makeSymlink("loop", destination: temp.url.path(percentEncoded: false))

        #expect(try await entries(temp.url, root: temp.url) == [
            folder("real"), file("real/inner.txt"), folder("link"), folder("loop"),
        ])
    }

    @Test func missingDirectoryOrOutsideRootThrows() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let missing = temp.url.appending(path: "missing", directoryHint: .isDirectory)

        await #expect(throws: SearchError.fileSystem(.notFound(missing))) {
            try await entries(missing, root: temp.url)
        }
        let outside = temp.url.deletingLastPathComponent()
        await #expect(throws: SearchError.fileSystem(.outsideProject(outside))) {
            try await entries(outside, root: temp.url)
        }
    }
}
