import Foundation
@testable import Kite
import Testing

/// The folders a single file must not open as its project (FR-PRJ-11, Supervisor decision): home, a volume root, `/`;
/// and the deepest-root match of a file over the open projects.
struct ProjectFolderBreadthTests {
    private let home = URL(filePath: "/Accounts/sam", directoryHint: .isDirectory)

    @Test func theHomeFolderIsTooBroadWithOrWithoutATrailingSlash() {
        #expect(ProjectFolderBreadth.isTooBroad(home, home: home, isVolume: false))
        #expect(ProjectFolderBreadth.isTooBroad(URL(filePath: "/Accounts/sam"), home: home, isVolume: false))
    }

    @Test func aVolumeRootIsTooBroad() {
        let volume = URL(filePath: "/Volumes/Archive", directoryHint: .isDirectory)
        #expect(ProjectFolderBreadth.isTooBroad(volume, home: home, isVolume: true))
    }

    @Test func theFileSystemRootIsTooBroad() {
        let root = URL(filePath: "/", directoryHint: .isDirectory)
        #expect(ProjectFolderBreadth.isTooBroad(root, home: home, isVolume: false))
    }

    @Test func anOrdinaryFolderIsNot() {
        let folder = home.appending(path: "Developer/harbor", directoryHint: .isDirectory)
        #expect(!ProjectFolderBreadth.isTooBroad(folder, home: home, isVolume: false))
        #expect(!ProjectFolderBreadth.isTooBroad(home.deletingLastPathComponent(), home: home, isVolume: false))
    }

    @Test func theDeepestContainingRootWinsAndAPrefixIsNoParent() {
        let outer = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
        let inner = outer.appending(path: "packages/kit", directoryHint: .isDirectory)
        let sibling = URL(filePath: "/Developer/harbor-docs", directoryHint: .isDirectory)
        let roots = [outer, inner, sibling]
        let inInner = inner.appending(path: "Sources/Kit.swift")
        #expect(ProjectRootMatch.deepest(containing: inInner, among: roots) == inner)
        #expect(ProjectRootMatch.deepest(containing: outer.appending(path: "a.swift"), among: roots) == outer)
        #expect(ProjectRootMatch.deepest(containing: sibling.appending(path: "a.md"), among: roots) == sibling)
        #expect(ProjectRootMatch.deepest(containing: URL(filePath: "/Developer/harborX/a.md"), among: roots) == nil)
    }
}
