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

    @Test func symlinksAreListedOnceAndNeverExpandable() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let root = try temp.makeDirectory("root")
        try temp.makeFile("root/target.txt")
        try temp.makeDirectory("root/targetDir")
        try temp.makeSymlink("root/linkToFile", destination: "target.txt")
        try temp.makeSymlink("root/linkToDir", destination: "targetDir")
        try temp.makeSymlink("root/loop", destination: ".")
        try temp.makeSymlink("root/self", destination: "self")

        let nodes = try await lister.children(of: root, options: ListingOptions())
        let byName = Dictionary(uniqueKeysWithValues: nodes.map { ($0.name, $0) })

        #expect(nodes.count == 6)
        let linkToFile = try #require(byName["linkToFile"])
        #expect(linkToFile.isSymlink && !linkToFile.isDirectory && !linkToFile.isExpandable)
        let linkToDir = try #require(byName["linkToDir"])
        #expect(linkToDir.isSymlink && linkToDir.isDirectory && !linkToDir.isExpandable)
        let loop = try #require(byName["loop"])
        #expect(loop.isSymlink && loop.isDirectory && !loop.isExpandable)
        let selfLoop = try #require(byName["self"])
        #expect(selfLoop.isSymlink && !selfLoop.isDirectory && !selfLoop.isExpandable)
        #expect(byName["targetDir"]?.isExpandable == true)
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
