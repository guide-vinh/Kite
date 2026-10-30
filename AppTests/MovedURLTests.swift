import Foundation
@testable import Kite
import Testing

/// `MovedURL.rebased`: which URLs a rename moves, compared component-wise.
struct MovedURLTests {
    private let folder = URL(filePath: "/project/src", directoryHint: .isDirectory)
    private let renamed = URL(filePath: "/project/Sources", directoryHint: .isDirectory)

    @Test func theRenamedItemItselfBecomesTheNewURL() {
        let file = URL(filePath: "/project/a b.swift", directoryHint: .notDirectory)
        let new = URL(filePath: "/project/c ü.swift", directoryHint: .notDirectory)
        #expect(MovedURL.rebased(file, from: file, to: new) == new)
    }

    @Test func aFileInsideTheRenamedFolderKeepsItsRelativePath() throws {
        let file = folder.appending(path: "deep/main.swift", directoryHint: .notDirectory)
        let moved = try #require(MovedURL.rebased(file, from: folder, to: renamed))
        #expect(moved.path(percentEncoded: false) == "/project/Sources/deep/main.swift")
        #expect(!moved.hasDirectoryPath)
    }

    @Test func folderWithATrailingSlashMatchesWithout() throws {
        let file = URL(filePath: "/project/src/main.swift", directoryHint: .notDirectory)
        let unslashed = URL(filePath: "/project/src", directoryHint: .notDirectory)
        let moved = try #require(MovedURL.rebased(file, from: unslashed, to: renamed))
        #expect(moved.path(percentEncoded: false) == "/project/Sources/main.swift")
    }

    @Test func aSiblingWithTheSameNamePrefixIsNotMoved() {
        let sibling = URL(filePath: "/project/srcfile.swift", directoryHint: .notDirectory)
        let siblingFolderFile = URL(filePath: "/project/src2/main.swift", directoryHint: .notDirectory)
        #expect(MovedURL.rebased(sibling, from: folder, to: renamed) == nil)
        #expect(MovedURL.rebased(siblingFolderFile, from: folder, to: renamed) == nil)
    }

    @Test func aParentOfTheRenamedItemIsNotMoved() {
        let parent = URL(filePath: "/project", directoryHint: .isDirectory)
        #expect(MovedURL.rebased(parent, from: folder, to: renamed) == nil)
    }
}
