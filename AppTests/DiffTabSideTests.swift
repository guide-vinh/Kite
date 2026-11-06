import CoreKit
import Foundation
@testable import Kite
import Testing

struct DiffTabSideTests {
    @Test func aSideThatStillHasTheFileStays() {
        #expect(DiffTabSide.unstaged.following(available: [.unstaged, .staged]) == .unstaged)
    }

    @Test func stagingFollowsToStaged() {
        #expect(DiffTabSide.unstaged.following(available: [.staged]) == .staged)
        #expect(DiffTabSide.untracked.following(available: [.staged]) == .staged)
    }

    @Test func unstagingFollowsBack() {
        #expect(DiffTabSide.staged.following(available: [.unstaged]) == .unstaged)
        #expect(DiffTabSide.staged.following(available: [.untracked]) == .untracked)
    }

    @Test func markResolvedFollowsToStaged() {
        #expect(DiffTabSide.conflicted.following(available: [.staged]) == .staged)
    }

    @Test func nothingLeftStaysPut() {
        #expect(DiffTabSide.staged.following(available: []) == nil)
    }

    @Test func aConflictHasNoRequest() {
        #expect(DiffTabKey(path: GitRepositoryPath("a"), side: .conflicted).request == nil)
    }

    @Test func aRenameSourceIsNotPartOfTheIdentity() {
        let path = GitRepositoryPath("new")
        #expect(DiffTabKey(path: path, originalPath: GitRepositoryPath("old"), side: .staged)
            == DiffTabKey(path: path, side: .staged))
        #expect(DiffTabKey(path: path, side: .staged) != DiffTabKey(path: path, side: .unstaged))
    }

    @Test func refreshFilterSeesGitMetadataRescansAndTheFilesFolder() {
        let file = URL(filePath: "/p/src/a.swift")
        let folder = URL(filePath: "/p/src", directoryHint: .isDirectory)
        let other = URL(filePath: "/p/docs", directoryHint: .isDirectory)
        let event = { (directories: Set<URL>, git: Bool, rescan: Bool) in
            FileChangeEvent(directories: directories, gitMetadataChanged: git, requiresRescan: rescan)
        }
        #expect(DiffRefreshFilter.isRelevant(event([folder], false, false), to: file))
        #expect(DiffRefreshFilter.isRelevant(event([other], true, false), to: file))
        #expect(DiffRefreshFilter.isRelevant(event([], false, true), to: file))
        #expect(!DiffRefreshFilter.isRelevant(event([other], false, false), to: file))
    }
}
