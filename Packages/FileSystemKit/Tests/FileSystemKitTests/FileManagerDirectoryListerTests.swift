import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

struct FileManagerDirectoryListerTests {
    let lister = FileManagerDirectoryLister(
        loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"),
        locale: Locale(identifier: "en_US")
    )

    @Test func sortsDirectoriesFirstThenFinderOrder() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let files = [
            "banana", "Apple", "aa", "AB", "Cherry", "file10", "file2", "file1", "Dao", "Đào", "Em",
            "nz", "ơn", "pa", "Ärger", "Az", "caf\u{E9}1", "cafe\u{301}2",
        ]
        for name in files {
            try temp.makeFile(name)
        }
        try temp.makeDirectory("zdir")
        try temp.makeDirectory("Adir")

        let names = try await lister.children(of: temp.url, options: ListingOptions()).map(\.name)

        #expect(names == [
            "Adir", "zdir",
            "aa", "AB", "Apple", "Ärger", "Az", "banana", "caf\u{E9}1", "cafe\u{301}2", "Cherry",
            "Dao", "Đào", "Em", "file1", "file2", "file10", "nz", "ơn", "pa",
        ])
    }

    @Test func collationFollowsTheInjectedLocale() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeFile("Zebra")
        try temp.makeFile("Ärger")
        let loggerFactory = LoggerFactory(subsystem: "FileSystemKitTests")
        let swedish = FileManagerDirectoryLister(loggerFactory: loggerFactory, locale: Locale(identifier: "sv_SE"))
        let english = FileManagerDirectoryLister(loggerFactory: loggerFactory, locale: Locale(identifier: "en_US"))

        let swedishNames = try await swedish.children(of: temp.url, options: ListingOptions()).map(\.name)
        let englishNames = try await english.children(of: temp.url, options: ListingOptions()).map(\.name)

        #expect(swedishNames == ["Zebra", "Ärger"])
        #expect(englishNames == ["Ärger", "Zebra"])
    }

    @Test func hiddenEntriesFollowTheOption() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeFile(".env")
        try temp.makeFile("visible")

        let hiddenOff = try await lister.children(of: temp.url, options: ListingOptions())
        #expect(hiddenOff.map(\.name) == ["visible"])

        let hiddenOn = try await lister.children(of: temp.url, options: ListingOptions(includeHidden: true))
        #expect(hiddenOn.map(\.name) == [".env", "visible"])
        #expect(hiddenOn.first?.isHidden == true)
        #expect(hiddenOn.last?.isHidden == false)
    }

    @Test func emptyDirectoryListsNothing() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        #expect(try await lister.children(of: temp.url, options: ListingOptions()).isEmpty)
    }

    @Test func listsOneLevelOnly() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeDirectory("child/grandchild")
        try temp.makeFile("child/grandchild/deep.txt")

        let nodes = try await lister.children(of: temp.url, options: ListingOptions())

        #expect(nodes.map(\.name) == ["child"])
        let child = try #require(nodes.first)
        #expect(child.isDirectory && child.isExpandable && !child.isSymlink && !child.isPackage)
        #expect(child.url == temp.url.appending(path: "child", directoryHint: .isDirectory))
    }

    @Test func permissionDenied() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let locked = try temp.makeDirectory("locked")
        let path = locked.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: path)
        defer {
            // Restore so the temp dir can be removed; failing here only leaks a temp dir.
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
        }

        await #expect(throws: FileSystemError.permissionDenied(locked)) {
            try await lister.children(of: locked, options: ListingOptions())
        }
    }

    @Test func regularFileIsNotADirectory() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let file = try temp.makeFile("plain.txt")

        await #expect(throws: FileSystemError.notADirectory(file)) {
            try await lister.children(of: file, options: ListingOptions())
        }
    }

    @Test func missingPathIsNotFound() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let missing = temp.url.appending(path: "missing", directoryHint: .isDirectory)

        await #expect(throws: FileSystemError.notFound(missing)) {
            try await lister.children(of: missing, options: ListingOptions())
        }
    }
}
