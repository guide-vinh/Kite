import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// SECFIX 4: a hovered or listed path in, or linked into, an automounted folder is never looked up; a click still
/// resolves it. The tests use `/net/kite-test-host-…` names, which are never created and never looked up by a
/// passing test (the guard refuses them before any file system call).
final class AutomountGuardTests {
    let root: URL
    let project: URL
    private static let remoteFile = "/net/kite-test-host-\(UUID().uuidString)/a.swift"

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "kite-secfix4-\(UUID().uuidString)")
        project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try Data("a".utf8).write(to: project.appending(path: "src/a.swift"))
        try FileManager.default.createSymbolicLink(
            atPath: project.appending(path: "remote.swift").path(percentEncoded: false),
            withDestinationPath: Self.remoteFile
        )
        try FileManager.default.createSymbolicLink(
            atPath: project.appending(path: "local.swift").path(percentEncoded: false),
            withDestinationPath: "src/a.swift"
        )
        try FileManager.default.createSymbolicLink(
            atPath: project.appending(path: "loop").path(percentEncoded: false), withDestinationPath: "loop"
        )
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private var projectPath: String {
        project.path(percentEncoded: false)
    }

    @Test func rootsIncludeTheStandardMapPoints() {
        let roots = TerminalAutomountGuard.roots()
        #expect(TerminalAutomountGuard.standardRoots.allSatisfy(roots.contains))
    }

    @Test(arguments: ["/net", "/net/host", "/net/host/a.png", "/Network/Servers/x"])
    func pathsUnderARootAreInside(path: String) {
        #expect(TerminalAutomountGuard.isInside(path, roots: TerminalAutomountGuard.standardRoots))
    }

    /// APFS is case- and normalization-insensitive: these reach the same automount triggers (SECFIX 2, F3).
    @Test(arguments: ["/NET/host", "/Net", "/network/x", "/NETWORK/Servers/x"])
    func otherSpellingsOfARootAreInside(path: String) {
        #expect(TerminalAutomountGuard.isInside(path, roots: TerminalAutomountGuard.standardRoots))
    }

    @Test func aDecomposedSpellingOfARootIsInside() {
        let roots = ["/Volumes/Caf\u{00E9}"]
        #expect(TerminalAutomountGuard.isInside("/volumes/cafe\u{0301}/x", roots: roots))
        #expect(TerminalAutomountGuard.isInside("/Volumes/CAF\u{00C9}", roots: roots))
        #expect(!TerminalAutomountGuard.isInside("/Volumes/Cafe/x", roots: roots))
    }

    @Test func anUpperCasePathUnderARootHasNoLocalPath() {
        #expect(TerminalAutomountGuard.localPath("/NET/kite-test-host-\(UUID())/a.swift", roots: ["/net"]) == nil)
    }

    @Test(arguments: ["/networks/x", "/netx", "/NETX/y", "/Users/net", "/"])
    func otherPathsAreNotInside(path: String) {
        #expect(!TerminalAutomountGuard.isInside(path, roots: TerminalAutomountGuard.standardRoots))
    }

    @Test func aPathUnderARootHasNoLocalPath() {
        #expect(TerminalAutomountGuard.localPath(Self.remoteFile, roots: ["/net"]) == nil)
        #expect(TerminalAutomountGuard.localPath("/tmp/../net/h/x", roots: ["/private/net"]) == nil)
    }

    @Test func aSymlinkIntoARootHasNoLocalPath() {
        let link = projectPath + "/remote.swift"
        #expect(TerminalAutomountGuard.localPath(link, roots: ["/net"]) == nil)
    }

    @Test func aLocalSymlinkResolvesToItsFile() {
        let local = TerminalAutomountGuard.localPath(projectPath + "/local.swift", roots: ["/net"])
        let expected = project.appending(path: "src/a.swift").resolvingSymlinksInPath()
        #expect(local.map { URL(filePath: $0).resolvingSymlinksInPath() } == expected)
    }

    @Test func aSymlinkLoopHasNoLocalPath() {
        #expect(TerminalAutomountGuard.localPath(projectPath + "/loop", roots: ["/net"]) == nil)
    }

    @Test func aMissingPathStaysAsWritten() {
        #expect(TerminalAutomountGuard.localPath("/kite-missing-\(UUID())/x/../y", roots: []) != nil)
    }

    @Test func hoverSkipsAPathLinkedIntoAnAutomountButStillOpensLocalOnes() {
        let remote = TerminalPathLocation(path: "remote.swift", line: 1, column: nil, cellRanges: [])
        let local = TerminalPathLocation(path: "src/a.swift", line: 1, column: nil, cellRanges: [])
        #expect(TerminalPathLocationResolver.resolve(
            remote, shellFolder: nil, projectRoot: projectPath, skipsAutomounts: true
        ) == nil)
        let opened = TerminalPathLocationResolver.resolve(
            local, shellFolder: nil, projectRoot: projectPath, skipsAutomounts: true
        )
        let file = project.appending(path: "src/a.swift").resolvingSymlinksInPath()
        #expect(opened == .openInEditor(file, TerminalFileLine(line: 1)))
    }

    @Test func hoverAndPrintedImagesSkipAnAbsoluteAutomountPath() {
        #expect(TerminalImagePathResolver.existingImage(at: "/net/h/a.png", avoiding: ["/net"]) == nil)
        let images = TerminalPrintedImages.resolve(
            TerminalImagePathDetector.paths(inText: "saved /net/kite-test-host/shot.png\n"),
            in: .init(shellFolder: nil, projectRoot: project, home: root)
        )
        #expect(images.isEmpty)
    }
}
