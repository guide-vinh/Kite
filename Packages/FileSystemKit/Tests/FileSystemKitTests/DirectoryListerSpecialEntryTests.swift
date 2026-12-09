import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// Symlinks and packages.
struct DirectoryListerSpecialEntryTests {
    let lister = FileManagerDirectoryLister(
        loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"),
        locale: Locale(identifier: "en_US")
    )

    /// FIXBASICS: a link to a folder opens as a folder; one to the folder it is in (or above) stays closed (no loop).
    @Test func symlinksAreListedOnceAndOnlyALinkToAnotherFolderExpands() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let root = try temp.makeDirectory("root")
        try temp.makeFile("root/target.txt")
        try temp.makeDirectory("root/targetDir")
        try temp.makeSymlink("root/linkToFile", destination: "target.txt")
        try temp.makeSymlink("root/linkToDir", destination: "targetDir")
        try temp.makeSymlink("root/loop", destination: ".")
        try temp.makeSymlink("root/self", destination: "self")
        try temp.makeSymlink("root/up", destination: "..")

        let nodes = try await lister.children(of: root, options: ListingOptions())
        let byName = Dictionary(uniqueKeysWithValues: nodes.map { ($0.name, $0) })

        #expect(nodes.count == 7)
        let linkToFile = try #require(byName["linkToFile"])
        #expect(linkToFile.isSymlink && !linkToFile.isDirectory && !linkToFile.isExpandable)
        let linkToDir = try #require(byName["linkToDir"])
        #expect(linkToDir.isSymlink && linkToDir.isDirectory && linkToDir.isExpandable)
        let loop = try #require(byName["loop"])
        #expect(loop.isSymlink && loop.isDirectory && !loop.isExpandable && loop.isLinkToItsOwnFolder)
        let up = try #require(byName["up"])
        #expect(up.isSymlink && up.isDirectory && !up.isExpandable)
        let selfLoop = try #require(byName["self"])
        #expect(selfLoop.isSymlink && !selfLoop.isDirectory && !selfLoop.isExpandable)
        #expect(byName["targetDir"]?.isExpandable == true)
    }

    /// FIXBASICS3 (hosted row basics2/r04-tree F32): opening a link to a folder lists the folder's children under the
    /// link's own URL (the tree passes the node's URL, which has no directory hint), not "is not a folder".
    @Test func aLinkToAFolderListsTheFolderUnderTheLink() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let root = try temp.makeDirectory("root")
        try temp.makeDirectory("root/folder")
        try temp.makeFile("root/folder/inside.txt")
        try temp.makeSymlink("root/dlink", destination: "folder")
        let nodes = try await lister.children(of: root, options: ListingOptions())
        let link = try #require(nodes.first { $0.name == "dlink" })

        let children = try await lister.children(of: link.url, options: ListingOptions())

        #expect(children.map(\.name) == ["inside.txt"])
        #expect(children.first?.url.deletingLastPathComponent().lastPathComponent == "dlink")
    }

    @Test func brokenSymlinkIsListedAsNonDirectory() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeSymlink("broken", destination: "does-not-exist")

        let nodes = try await lister.children(of: temp.url, options: ListingOptions())

        let broken = try #require(nodes.first)
        #expect(nodes.count == 1)
        #expect(broken.name == "broken")
        #expect(broken.isSymlink && !broken.isDirectory && !broken.isExpandable)
    }

    @Test func packageIsALeaf() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeDirectory("Foo.app/Contents")

        let nodes = try await lister.children(of: temp.url, options: ListingOptions())

        let package = try #require(nodes.first)
        #expect(package.name == "Foo.app")
        #expect(package.isPackage && package.isDirectory && !package.isExpandable)
    }
}
