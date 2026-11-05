import CoreKit
import Foundation
@testable import Kite
import Testing

/// Round 3 item 6: the file tree's trailing status letter uses the Changes list's status (same `GitChangeStatus`, so
/// the
/// same letters and tokens through `StatusBadgeView`). Added, modified, deleted, untracked and unchanged file rows;
/// folders get none; a file both staged and modified shows its working-tree change; no letters without a status.
@MainActor
struct TreeStatusLettersTests {
    private static let root = GitStatusFactory.root

    private static func file(_ path: String) -> URL {
        root.appending(path: path, directoryHint: .notDirectory)
    }

    private static let letters = TreeStatusLetters(state: .ready(GitStatusPresentation(status: GitStatusFactory.status(
        changes: [
            GitStatusFactory.change("Sources/New.swift", index: .added),
            GitStatusFactory.change("Sources/Edited.swift", worktree: .modified),
            GitStatusFactory.change("Old.swift", index: .deleted),
            GitStatusFactory.change("notes.md", kind: .untracked),
            GitStatusFactory.change("Both.swift", index: .added, worktree: .modified),
        ]
    ))))

    @Test func fileRowsMapToTheChangesListStatus() {
        #expect(Self.letters.status(for: Self.file("Sources/New.swift"), isDirectory: false) == .added)
        #expect(Self.letters.status(for: Self.file("Sources/Edited.swift"), isDirectory: false) == .modified)
        #expect(Self.letters.status(for: Self.file("Old.swift"), isDirectory: false) == .deleted)
        #expect(Self.letters.status(for: Self.file("notes.md"), isDirectory: false) == .untracked)
        #expect(Self.letters.status(for: Self.file("Sources/Clean.swift"), isDirectory: false) == nil)
    }

    @Test func letterAndColourAreTheChangesListOnes() throws {
        let added = try #require(Self.letters.status(for: Self.file("Sources/New.swift"), isDirectory: false))
        let change = GitStatusFactory.change("Sources/New.swift", index: .added)
        let listRow = GitChangeRow(change: change, section: .staged)
        #expect(added == listRow.status)
        #expect(added.badgeLetter == listRow.status.badgeLetter)
        #expect(added.badgeTextAsset == .statusAddedText)
    }

    @Test func foldersGetNoLetter() {
        let folder = Self.root.appending(path: "Sources", directoryHint: .isDirectory)
        #expect(Self.letters.status(for: folder, isDirectory: true) == nil)
        // Even a path that is a changed file's gets none when the tree lists it as a folder.
        #expect(Self.letters.status(for: Self.file("notes.md"), isDirectory: true) == nil)
    }

    @Test func workingTreeChangeWinsOverTheStagedOne() {
        #expect(Self.letters.status(for: Self.file("Both.swift"), isDirectory: false) == .modified)
    }

    /// The git panel publishes the letters with its status (one status read serves the list and the tree) and clears
    /// them when the folder stops being a repository.
    @Test func gitPanelPublishesTheLettersWithItsStatus() async {
        let status = GitStatusFactory.status(changes: [GitStatusFactory.change("a.txt", kind: .untracked)])
        let service = FakeGitService(result: .success(status))
        let panel = GitPanelViewModel(
            projectRoot: Self.root, errors: WorkspaceErrorReporter(), logger: WorkspaceFixture.logger
        )
        #expect(panel.treeStatusLetters == .none)
        panel.attach(service)
        await panel.waitUntilIdle()
        #expect(panel.treeStatusLetters.status(for: Self.file("a.txt"), isDirectory: false) == .untracked)
        #expect(await service.callCount == 1)
        await service.setResult(.failure(.notARepository))
        panel.requestRefresh()
        await panel.waitUntilIdle()
        #expect(panel.treeStatusLetters == .none)
    }

    @Test func noStatusNoLetters() {
        for state in [GitPanelState.waitingForEnvironment, .loading, .notARepository, .unavailable] {
            #expect(TreeStatusLetters(state: state) == .none)
        }
        #expect(TreeStatusLetters.none.status(for: Self.file("notes.md"), isDirectory: false) == nil)
    }
}
