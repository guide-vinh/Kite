import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// Runs against a real temporary directory, removed after each test.
struct SwiftPackageLocatorTests {
    private static let manifest = "// swift-tools-version: 6.0\n"

    private func makePackage(_ folder: String, in directory: TemporaryDirectory) throws {
        if !folder.isEmpty {
            try directory.makeDirectory(folder)
        }
        try directory.makeFile(folder.isEmpty ? "Package.swift" : folder + "/Package.swift", contents: Self.manifest)
    }

    @Test func findsPackagesUpToDepthTwoSortedByPath() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        for folder in ["", "alpha", "alpha/beta", "alpha/beta/gamma", "Packages/My Kit"] {
            try makePackage(folder, in: directory)
        }
        let lines = SwiftPackageLocator().tasks(in: directory.url).tasks.map(\.commandLine)
        #expect(lines == [
            "swift build", "swift test",
            "swift build --package-path 'Packages/My Kit'", "swift test --package-path 'Packages/My Kit'",
            "swift build --package-path alpha", "swift test --package-path alpha",
            "swift build --package-path alpha/beta", "swift test --package-path alpha/beta",
        ])
    }

    @Test func tasksRunFromTheRootWithDistinctNamesAndIDs() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try makePackage("", in: directory)
        try makePackage("tools", in: directory)
        let tasks = SwiftPackageLocator().tasks(in: directory.url).tasks
        #expect(tasks.map(\.name) == ["build", "test", "build (tools)", "test (tools)"])
        #expect(tasks.allSatisfy { $0.kind == .swiftPackage && $0.folder.isEmpty })
        #expect(Set(tasks.map(\.id)).count == tasks.count)
    }

    @Test func hiddenBuildAndNodeModulesFoldersAreNotEntered() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        for folder in [".build/checkouts", ".hidden", "node_modules/dep", "web/node_modules", "src/.cache"] {
            try makePackage(folder, in: directory)
        }
        #expect(SwiftPackageLocator().tasks(in: directory.url).tasks.isEmpty)
    }

    @Test func symlinkedFoldersAreNotEntered() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let outside = try TemporaryDirectory()
        defer { outside.remove() }
        try makePackage("linked", in: outside)
        try directory.makeSymlink(
            "link",
            destination: outside.url.appending(path: "linked").path(percentEncoded: false)
        )
        try directory.makeSymlink("parent", destination: outside.url.path(percentEncoded: false))
        #expect(SwiftPackageLocator().tasks(in: directory.url).tasks.isEmpty)
    }

    @Test func aFolderNamedPackageSwiftIsNoManifest() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeDirectory("Package.swift")
        #expect(SwiftPackageLocator().tasks(in: directory.url).tasks.isEmpty)
    }

    @Test func untypeablePackagePathIsSkippedAndCounted() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try makePackage("back\\slash", in: directory)
        try makePackage("fine", in: directory)
        let result = SwiftPackageLocator().tasks(in: directory.url)
        #expect(result.tasks.map(\.name) == ["build (fine)", "test (fine)"])
        #expect(result.skippedNames == 1)
    }

    @Test func depthComesFromTheLimit() throws {
        #expect(FileSystemLimits.swiftPackageSearchDepth == 2)
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try makePackage("one", in: directory)
        #expect(SwiftPackageLocator(maxDepth: 0).tasks(in: directory.url).tasks.isEmpty)
    }
}
