import CoreKit
import Foundation
import GitKit
@testable import Kite
import Testing

/// G5: the name sheet's view model: the prefilled suggestion, live validation from the pure rules (the first issue as
/// text), Create's enabled state, progress, a failure kept in the sheet with the name, and the base-not-recorded
/// worktree handed on as created.
@MainActor
struct WorktreeNamePromptTests {
    private final class Finished {
        var created: [WorktreeNamePromptViewModel.Created] = []
    }

    private let finished = Finished()

    private func prompt(
        context: GitWorktreeContext = WorktreeFixtures.context(),
        service: FakeWorktreeService
    ) -> WorktreeNamePromptViewModel {
        let finished = finished
        return WorktreeNamePromptViewModel(
            project: WorktreeFixtures.main,
            context: context,
            issues: { service.branchNameIssues($0, in: $1) },
            add: { branch throws(GitError) in
                try await service.addWorktree(branch: branch, in: WorktreeFixtures.main)
            },
            finish: { finished.created.append($0) }
        )
    }

    @Test func theSuggestionIsPrefilledAndUsable() {
        let prompt = prompt(service: FakeWorktreeService(context: .success(WorktreeFixtures.context())))
        #expect(prompt.name == "ai-session-1")
        #expect(prompt.issueMessage == nil)
        #expect(prompt.canCreate)
        #expect(prompt.folder?.path(percentEncoded: false) == "/work/Kite-worktrees/ai-session-1/")
        #expect(prompt.origin == .branch("main"))
    }

    @Test func theFirstIssueIsShownAsTextAndCreateIsDisabled() {
        let context = WorktreeFixtures.context(branches: ["main", "feature/x"], folders: ["taken"])
        let prompt = prompt(context: context, service: FakeWorktreeService(context: .success(context)))
        let cases: [(String, GitBranchNameIssue)] = [
            ("", .empty),
            ("has space", .forbiddenCharacter),
            ("Main", .branchExists(existing: "main")),
            ("feature", .branchPathConflict(existing: "feature/x")),
            ("taken", .folderExists(name: "taken")),
            ("-x", .startsWithDash),
        ]
        for (name, issue) in cases {
            prompt.name = name
            #expect(prompt.issueMessage == issue.message, "\(name)")
            #expect(!prompt.canCreate, "\(name)")
            #expect(prompt.folder == nil, "no folder line for an unusable name: \(name)")
        }
        prompt.name = "feature/y"
        #expect(prompt.issueMessage == nil)
        #expect(prompt.canCreate)
        #expect(prompt.folder?.lastPathComponent == "feature-y", "the slug turns / into -")
    }

    @Test func theFolderLineIsTheFolderTheServiceCreates() {
        let context = WorktreeFixtures.context()
        let prompt = prompt(context: context, service: FakeWorktreeService(context: .success(context)))
        prompt.name = "fix login flow"
        #expect(prompt.folder == nil, "a name with a space is refused, so no folder is shown")
        prompt.name = "fix/login-flow"
        let expected = context.containerFolder.appending(
            path: GitBranchNameRules.slug(for: "fix/login-flow"), directoryHint: .isDirectory
        )
        #expect(prompt.folder == expected)
        #expect(prompt.folder?.path(percentEncoded: false) == "/work/Kite-worktrees/fix-login-flow/")
    }

    @Test func aDetachedHeadNamesItsShortCommit() {
        let context = WorktreeFixtures.context(currentBranch: nil)
        let prompt = prompt(context: context, service: FakeWorktreeService(context: .success(context)))
        #expect(prompt.origin == .detached(shortID: "1a2b3c4"))
    }

    @Test func createShowsProgressAndASecondTriggerDoesNothing() async {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context()))
        await service.script(add: .success(WorktreeFixtures.linkedWorktree()))
        await service.holdAdds()
        let prompt = prompt(service: service)
        let first = Task { await prompt.create() }
        #expect(await waitUntil { prompt.isCreating })
        #expect(!prompt.canCreate)
        await prompt.create() // Returns at once: git already works.
        await service.openGate()
        await first.value
        #expect(await service.adds.count == 1)
        let created = WorktreeNamePromptViewModel.Created(
            folder: WorktreeFixtures.linked, branch: "ai-session-1", baseNotRecorded: false
        )
        #expect(finished.created == [created])
    }

    @Test func aFailureStaysInTheSheetWithTheName() async {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context()))
        await service.script(add: .failure(.worktreeAddFailed(output: "fatal: hook said no")))
        let prompt = prompt(service: service)
        prompt.name = "mine"
        await prompt.create()
        #expect(prompt.failure?.message(locale: Locale(identifier: "vi"))
            == GitError.worktreeAddFailed(output: "").message(locale: Locale(identifier: "vi")))
        #expect(prompt.failureDetail == "fatal: hook said no")
        #expect(prompt.name == "mine")
        #expect(prompt.canCreate, "the user can try again")
        #expect(finished.created.isEmpty)
        prompt.name = "mine2"
        prompt.nameChanged()
        #expect(prompt.failure == nil, "typing clears the failure")
    }

    @Test func aBaseThatWasNotRecordedStillCountsAsCreated() async {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context()))
        await service.script(add: .failure(.worktreeBaseNotRecorded))
        let prompt = prompt(service: service)
        await prompt.create()
        #expect(finished.created == [.init(
            folder: WorktreeFixtures.container.appending(path: "ai-session-1", directoryHint: .isDirectory),
            branch: "ai-session-1", baseNotRecorded: true
        )])
    }
}
