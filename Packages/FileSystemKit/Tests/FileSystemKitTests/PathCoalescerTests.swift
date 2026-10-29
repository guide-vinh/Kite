import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

struct PathCoalescerTests {
    static let rootPath = "/workspace/project"
    static let root = URL(fileURLWithPath: rootPath, isDirectory: true)
    let coalescer = PathCoalescer(callerRoot: root, resolvedRootPath: rootPath)

    static func directory(_ relative: String) -> URL {
        root.appending(path: relative, directoryHint: .isDirectory).standardized
    }

    func coalesce(_ relativePaths: [String], flags: RawFileEventFlags = []) -> FileChangeEvent? {
        coalescer.coalesce(relativePaths.map { RawFileEvent(path: "\(Self.rootPath)/\($0)", flags: flags) })
    }

    @Test(arguments: [".git/objects/ab/cdef", ".git/logs/HEAD", ".git/lfs/objects/x", "sub/.git/objects/pack/p"])
    func gitNoiseOnlyGivesNoEvent(path: String) {
        #expect(coalesce([path]) == nil)
    }

    @Test func noiseDoesNotHideRealChanges() {
        let event = coalesce([".git/objects/ab/cdef", "src/main.swift"])
        #expect(event == FileChangeEvent(
            directories: [Self.directory("src")],
            gitMetadataChanged: false,
            requiresRescan: false
        ))
    }

    @Test(arguments: [
        ".git/HEAD", ".git/index", ".git/refs/heads/x", ".git/packed-refs", ".git/MERGE_HEAD",
        ".git/CHERRY_PICK_HEAD", ".git/REVERT_HEAD", ".git/rebase-merge/done", ".git/rebase-merge",
        ".git/rebase-apply/next",
    ])
    func gitMetadataSetsFlag(path: String) throws {
        let event = try #require(coalesce([path]))
        #expect(event.gitMetadataChanged)
        #expect(!event.requiresRescan)
    }

    @Test(arguments: [".git/index.lock", ".git/config", ".git/refs"])
    func otherGitPathsAreNormal(path: String) throws {
        let event = try #require(coalesce([path]))
        #expect(!event.gitMetadataChanged)
        let parent = (path as NSString).deletingLastPathComponent
        #expect(event.directories == [Self.directory(parent)])
    }

    @Test func fileInRootMapsToRoot() {
        #expect(coalesce(["README.md"])?.directories == [Self.root.standardized])
    }

    @Test func rootItselfMapsToRoot() {
        let event = coalescer.coalesce([RawFileEvent(path: Self.rootPath)])
        #expect(event?.directories == [Self.root.standardized])
    }

    @Test func nestedFileMapsToParent() {
        #expect(coalesce(["a/b/c.txt"])?.directories == [Self.directory("a/b")])
    }

    @Test func duplicatesCollapse() {
        let event = coalesce(["src/a.swift", "src/b.swift", "src/a.swift", "src/c.swift", "docs/x.md"])
        #expect(event?.directories == [Self.directory("src"), Self.directory("docs")])
    }

    @Test func pathsOutsideRootAreIgnored() {
        let outside = [RawFileEvent(path: "/workspace/other/file"), RawFileEvent(path: "/workspace/project-two/f")]
        #expect(coalescer.coalesce(outside) == nil)
    }

    @Test(arguments: [
        RawFileEventFlags.mustScanSubDirs, .userDropped, .kernelDropped, .rootChanged,
    ])
    func dropFlagsRequireRescan(flag: RawFileEventFlags) throws {
        let event = try #require(coalesce(["src/a.swift"], flags: flag))
        #expect(event.requiresRescan)
    }

    @Test func rescanFlagOnPathOutsideRootStillReported() throws {
        let event = try #require(coalescer.coalesce([RawFileEvent(path: "/workspace", flags: .rootChanged)]))
        #expect(event.requiresRescan)
        #expect(event.directories.isEmpty)
    }

    @Test func emptyBatchGivesNoEvent() {
        #expect(coalescer.coalesce([]) == nil)
    }

    @Test func resolvedRootMapsBackToCallerURL() {
        let callerRoot = URL(fileURLWithPath: "/var/folders/xy/T/project", isDirectory: true)
        let symlinked = PathCoalescer(callerRoot: callerRoot, resolvedRootPath: "/private/var/folders/xy/T/project")

        let event = symlinked.coalesce([RawFileEvent(path: "/private/var/folders/xy/T/project/src/a.swift")])

        #expect(event?.directories == [callerRoot.appending(path: "src", directoryHint: .isDirectory)])
    }

    @Test func realSymlinkedRootMapsBackToCallerURL() throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let real = try temp.makeDirectory("real")
        let link = try temp.makeSymlink("link", destination: "real")
        let resolvedRealPath = try #require(PathCoalescer.realPath(of: real))
        let symlinked = PathCoalescer(root: link)

        #expect(symlinked.resolvedRootPath == resolvedRealPath)
        #expect(resolvedRealPath != link.path(percentEncoded: false))

        let event = symlinked.coalesce([RawFileEvent(path: resolvedRealPath + "/sub/file.txt")])

        #expect(event?.directories == [link.appending(path: "sub", directoryHint: .isDirectory).standardized])
    }
}
