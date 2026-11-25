import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// G5, Remove Worktree… over a fake service: the decision table (main, locked, clean, dirty, unmerged, both), that
/// `discardingChanges: true` is passed only after the second confirmation, that a Cancel in the project's close
/// questions removes nothing, and where failures go. No branch is ever deleted (the protocol has no such call).
@MainActor
struct WorktreeRemovalTests {
    private final class Recorder {
        var closed: [URL] = []
        var closeAnswer = true
        var reports: [(GitError, URL?)] = []
        var forgotten: [URL] = []
        var changed: [(URL, URL?)] = []
    }

    private let recorder = Recorder()

    private func removal(_ service: FakeWorktreeService) -> WorktreeRemovalViewModel {
        let recorder = recorder
        return WorktreeRemovalViewModel(.init(
            service: { service },
            closeProject: { url in
                recorder.closed.append(url)
                return recorder.closeAnswer
            },
            report: { recorder.reports.append(($0, $1)) },
            forgetRecent: { recorder.forgotten.append($0) },
            worktreesChanged: { recorder.changed.append(($0, $1)) },
            logger: Logger(subsystem: "kite.tests", category: "WorktreeRemovalTests")
        ))
    }

    private func begin(_ check: GitWorktreeRemovalCheck) async -> (WorktreeRemovalViewModel, FakeWorktreeService) {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context(linked: true)))
        await service.script(check: .success(check))
        let removal = removal(service)
        await removal.begin(
            WorktreeFixtures.linked, mainWorktree: WorktreeFixtures.main, origin: WorktreeFixtures.main, errors: nil
        )
        return (removal, service)
    }

    @Test func theDecisionTable() {
        typealias Case = (check: GitWorktreeRemovalCheck, expected: WorktreeRemovalStep)
        let main = WorktreeFixtures.check(isMain: true)
        let locked = WorktreeFixtures.check(changed: ["a"], locked: "on a USB disk", isLocked: true)
        let clean = WorktreeFixtures.check()
        let dirty = WorktreeFixtures.check(changed: ["a.txt"])
        let unmerged = WorktreeFixtures.check(unmerged: 2)
        let both = WorktreeFixtures.check(changed: ["a.txt"], unmerged: 2)
        let cases: [Case] = [
            (main, .refusedMain(main)), (locked, .refusedLocked(locked)), (clean, .confirm(clean)),
            (dirty, .refused(dirty)), (unmerged, .refused(unmerged)), (both, .refused(both)),
        ]
        for (check, expected) in cases {
            #expect(WorktreeRemovalStep.first(for: check) == expected)
        }
    }

    @Test func aCleanWorktreeIsRemovedWithoutDiscardingAfterOneConfirmation() async throws {
        let (removal, service) = await begin(WorktreeFixtures.check())
        let prompt = try #require(removal.prompt)
        #expect(prompt.origin == WorktreeFixtures.main)
        #expect(await service.removals.isEmpty, "the check removes nothing")
        await removal.confirm(prompt)
        #expect(await service.removals.map(\.discardingChanges) == [false])
        #expect(await service.removals.map(\.worktree) == [WorktreeFixtures.linked])
        #expect(recorder.closed == [WorktreeFixtures.linked], "the project closes before git runs")
        #expect(recorder.forgotten == [WorktreeFixtures.linked])
        #expect(removal.prompt == nil)
    }

    @Test(arguments: [
        WorktreeFixtures.check(changed: ["a.txt"]),
        WorktreeFixtures.check(unmerged: 3),
        WorktreeFixtures.check(changed: ["a.txt", "b.txt"], unmerged: 1),
    ])
    func refusedWorkNeedsTheSecondConfirmation(check: GitWorktreeRemovalCheck) async throws {
        let (removal, service) = await begin(check)
        let refusal = try #require(removal.prompt)
        #expect(refusal.step == .refused(check))
        await removal.confirm(refusal) // The refusal has no destructive button: nothing happens.
        #expect(await service.removals.isEmpty)
        removal.removeAnyway(refusal)
        let loss = try #require(removal.prompt)
        #expect(loss.step == .confirmLoss(check))
        #expect(await service.removals.isEmpty, "Remove Anyway… only shows the second dialog")
        await removal.confirm(loss)
        #expect(await service.removals.map(\.discardingChanges) == [true])
    }

    @Test func cancelOnEitherDialogRemovesNothing() async throws {
        let (removal, service) = await begin(WorktreeFixtures.check(changed: ["a.txt"]))
        removal.cancel()
        #expect(removal.prompt == nil)
        let (second, secondService) = await begin(WorktreeFixtures.check(changed: ["a.txt"]))
        try second.removeAnyway(#require(second.prompt))
        second.cancel()
        #expect(await service.removals.isEmpty)
        #expect(await secondService.removals.isEmpty)
        #expect(recorder.closed.isEmpty)
    }

    /// The alert's dismissal may cancel just before its button's action runs: the presented prompt still counts.
    @Test func aButtonAfterTheDismissalStillActsOnThePresentedPrompt() async throws {
        let (removal, service) = await begin(WorktreeFixtures.check(changed: ["a.txt"]))
        let refusal = try #require(removal.prompt)
        removal.cancel()
        removal.removeAnyway(refusal)
        let loss = try #require(removal.prompt)
        removal.cancel()
        await removal.confirm(loss)
        #expect(await service.removals.map(\.discardingChanges) == [true])
    }

    @Test(arguments: [WorktreeFixtures.check(isMain: true), WorktreeFixtures.check(locked: "x", isLocked: true)])
    func mainAndLockedHaveNoOverride(check: GitWorktreeRemovalCheck) async throws {
        let (removal, service) = await begin(check)
        let prompt = try #require(removal.prompt)
        removal.removeAnyway(prompt)
        #expect(removal.prompt == prompt, "no second dialog")
        await removal.confirm(prompt)
        #expect(await service.removals.isEmpty)
    }

    @Test func aCancelInTheCloseQuestionsRemovesNothing() async throws {
        recorder.closeAnswer = false
        let (removal, service) = await begin(WorktreeFixtures.check())
        try await removal.confirm(#require(removal.prompt))
        #expect(recorder.closed == [WorktreeFixtures.linked])
        #expect(await service.removals.isEmpty)
        #expect(recorder.reports.isEmpty)
    }

    @Test func aFailedRemovalGoesToTheMainProjectsBanner() async throws {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context(linked: true)))
        await service.script(check: .success(WorktreeFixtures.check()), removeError: .worktreeRemoveFailed(output: "x"))
        let removal = removal(service)
        await removal.begin(
            WorktreeFixtures.linked, mainWorktree: WorktreeFixtures.main, origin: WorktreeFixtures.linked, errors: nil
        )
        try await removal.confirm(#require(removal.prompt))
        #expect(recorder.reports.map(\.0) == [.worktreeRemoveFailed(output: "x")])
        #expect(recorder.reports.map(\.1) == [WorktreeFixtures.main])
        #expect(recorder.forgotten.isEmpty)
    }

    @Test func aFailedCheckGoesToTheCallingWindow() async {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context()))
        let removal = removal(service)
        let errors = WorkspaceErrorReporter()
        await removal.begin(
            WorktreeFixtures.linked, mainWorktree: WorktreeFixtures.main, origin: WorktreeFixtures.main, errors: errors
        )
        #expect(removal.prompt == nil)
        #expect(errors.message == GitError.worktreeNotFound.localizedDescription)
    }
}
