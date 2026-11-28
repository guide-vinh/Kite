import CoreKit
import Foundation
@testable import Kite
import Testing

/// The discard card's gate, errors and the serial queue, over recording fakes.
extension GitChangesViewModelTests {
    // MARK: Discard gate

    @Test func noCallBeforeConfirmAndNoneAfterCancelEscOrReturn() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        for answer in [model.cancelDiscard, model.dismiss, model.confirm] {
            model.userSelected([id("m.txt", .unstaged), id("u.txt", .untracked)])
            model.requestDiscardOfSelection()
            await model.waitUntilCountsLoad()
            #expect(model.discardRequest != nil)
            answer()
            #expect(model.discardRequest == nil)
            await model.waitUntilIdle()
        }
        #expect(await fixture.index.calls.isEmpty)
        #expect(await fixture.fileOperator.calls.isEmpty)
    }

    @Test func confirmRunsBothHalvesOfAMixedSelection() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        model.userSelected([id("m.txt", .unstaged), id("u.txt", .untracked)])
        model.requestDiscardOfSelection()
        model.confirmDiscard()
        await model.waitUntilIdle()
        let trashed = Factory.root.appending(path: "u.txt", directoryHint: .notDirectory)
        #expect(await fixture.index.calls == [.discard(paths("m.txt"))])
        #expect(await fixture.fileOperator.calls == [.moveToTrash(item: trashed, root: Factory.root)])
    }

    @Test func backspaceOnAStagedOrConflictedSelectionDoesNothing() async throws {
        let conflicted = Factory.change("c.txt", kind: .unmerged)
        let (_, workspace) = try await started(Self.changes + [conflicted])
        let model = workspace.changes
        model.userSelected([id("s.txt", .staged), id("c.txt", .conflicted)])
        #expect(!model.canDiscardSelection)
        model.requestDiscardOfSelection()
        #expect(model.discard.phase == .idle)
    }

    @Test func theCardWaitsForTheCountsOffTheUnstagedSide() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        let lines = [GitDiffLine(kind: .addition, text: "a", oldLineNumber: nil, newLineNumber: 1)]
        let hunk = GitDiffHunk(oldStart: 0, oldCount: 0, newStart: 1, newCount: 1, heading: "", lines: lines)
        await fixture.diff.setResult(.success(.diff(GitFileDiff(change: .modified, hunks: [hunk]))))
        model.userSelected([id("m.txt", .unstaged)])
        model.requestDiscardOfSelection()
        #expect(model.discardRequest == nil, "loaded before the card shows")
        await model.waitUntilCountsLoad()
        #expect(model.discardCard(locale: Locale(identifier: "en"))?.message.contains("1 added and 0 removed") == true)
        // The click's diff tab reads the same side; nothing asks for another.
        let request = GitDiffRequest(path: GitRepositoryPath("m.txt"), source: .unstaged)
        #expect(await fixture.diff.requests.allSatisfy { $0 == request })
        #expect(await fixture.diff.requests.contains(request))
    }

    @Test func aDiffFailureFallsBackToTheCardWithoutCounts() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        await fixture.diff.setResult(.failure(.unsupportedPath))
        try model.requestDiscard([row("m.txt", .unstaged, in: model)])
        await model.waitUntilCountsLoad()
        #expect(model.discardCard(locale: Locale(identifier: "en"))?.message.contains("m.txt") == true)
        #expect(workspace.errorMessage == nil, "the card still says what is lost")
    }

    /// VIGIT: the card is worded in the view's language, not the process's (English here).
    @Test func theCardIsWordedInTheGivenLocale() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        await fixture.diff.setResult(.failure(.unsupportedPath))
        try model.requestDiscard([row("m.txt", .unstaged, in: model)])
        await model.waitUntilCountsLoad()
        let vi = try LocalizationBundle.bundle(for: "vi")
        let action = vi.localizedString(forKey: "git.discard.action", value: nil, table: "Git")
        let card = try #require(model.discardCard(locale: Locale(identifier: "vi")))
        #expect(card.action == action)
        #expect(card.action != model.discardCard(locale: Locale(identifier: "en"))?.action)
    }

    @Test func theStrictGateSkipsAndTellsTheUser() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        try model.requestDiscard([row("u.txt", .untracked, in: model)]) // No click: opening the fake file would report.
        #expect(model.discardRequest != nil)
        // Between the card and the click, something staged the file.
        await fixture.git.setResult(.success(Factory.status(changes: [Factory.change("u.txt", index: .added)])))
        model.confirmDiscard()
        await model.waitUntilIdle()
        #expect(await fixture.fileOperator.calls.isEmpty)
        #expect(workspace.errorMessage == GitChangesText.trashSkipped(1))
    }

    @Test func anotherPopupClosesTheCardWithoutRunningIt() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        model.userSelected([id("u.txt", .untracked)])
        model.requestDiscardOfSelection()
        workspace.showFindInFiles()
        #expect(model.discardRequest == nil)
        await model.waitUntilIdle()
        #expect(await fixture.fileOperator.calls.isEmpty)
    }

    // MARK: Errors and the queue

    @Test func aFailureIsReadableAndTheListStillRefreshes() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        await fixture.index.setFailure(.commandFailed(exitCode: 128))
        let before = await fixture.git.callCount
        model.stageAll()
        await model.waitUntilIdle()
        #expect(workspace.errorMessage == BranchPopupText.failure(.commandFailed(exitCode: 128), during: .staging))
        #expect(workspace.errorMessage?.contains("128") == false)
        #expect(await fixture.git.callCount >= before + 2, "the operation's status, then the refresh")
    }

    @Test func anUnsupportedPathReadsAsItsOwnError() async throws {
        let bytes = GitFileChange(
            pathBytes: [0x61, 0xFF], originalPathBytes: nil, indexStatus: .unmodified, worktreeStatus: .untracked,
            kind: .untracked, isSubmodule: false
        )
        let (_, workspace) = try await started([bytes])
        let model = workspace.changes
        try model.requestDiscard([#require(model.presentation?.rows(in: .untracked).first)])
        model.confirmDiscard()
        await model.waitUntilIdle()
        #expect(workspace.errorMessage == GitError.unsupportedPath.errorDescription)
    }

    @Test func aTrashFailureReachesTheBanner() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        let item = Factory.root.appending(path: "u.txt", directoryHint: .notDirectory)
        await fixture.fileOperator.setFailure(.permissionDenied(item))
        try model.requestDiscard([row("u.txt", .untracked, in: model)])
        model.confirmDiscard()
        await model.waitUntilIdle()
        #expect(workspace.errorMessage == FileSystemError.permissionDenied(item).errorDescription)
    }

    @Test func aBurstRunsOneAtATimeInOrder() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        await fixture.index.setDelay(.milliseconds(5))
        for name in ["m.txt", "n.txt", "both.txt"] {
            model.userSelected([id(name, .unstaged)])
            model.toggleSelection()
        }
        await model.waitUntilIdle()
        #expect(await fixture.index.calls == [
            .stage(paths("m.txt")), .stage(paths("n.txt")), .stage(paths("both.txt")),
        ])
        #expect(await fixture.index.peakConcurrency == 1)
    }

    @Test func aRefreshReachesTheListAfterTheBurst() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        model.stageAll()
        await fixture.git.setResult(.success(Factory.status(changes: [Factory.change("m.txt", index: .modified)])))
        await model.waitUntilIdle()
        #expect(workspace.git.changedFileCount == 1)
    }
}
