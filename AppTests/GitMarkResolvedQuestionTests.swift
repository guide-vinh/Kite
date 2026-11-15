import CoreKit
import Foundation
@testable import Kite
import Testing

/// Review B-m7: one rule for Mark resolved from a Changes row and from the diff header's chip. A file that still holds
/// conflict regions on disk asks first ("Mark resolved anyway?"); Cancel marks nothing, Mark Resolved marks it as it
/// is; a file without markers is marked at once.
@MainActor
struct GitMarkResolvedQuestionTests {
    typealias Factory = GitStatusFactory

    private static let conflicted = [Factory.change("c.txt", kind: .unmerged), Factory.change("d.txt", kind: .unmerged)]
    private static let markers = "<<<<<<< HEAD\nmain\n=======\nother\n>>>>>>> other\n"

    private func started() async -> (fixture: WorkspaceFixture, workspace: WorkspaceViewModel) {
        let fixture = WorkspaceFixture(
            gitResult: .success(Factory.status(changes: Self.conflicted)),
            watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        fixture.textFiles.setText(
            Self.markers, at: Factory.root.appending(path: "c.txt"), fingerprint: FakeTextFileService.fingerprint(1)
        )
        fixture.textFiles.setText(
            "resolved\n", at: Factory.root.appending(path: "d.txt"), fingerprint: FakeTextFileService.fingerprint(2)
        )
        let workspace = fixture.makeWorkspace(project: Factory.root)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        return (fixture, workspace)
    }

    private func row(_ path: String, in model: GitChangesViewModel) throws -> GitChangeRow {
        try #require(model.presentation?.rows(in: .conflicted).first { $0.path == path })
    }

    @Test func aRowWithMarkersLeftAsksAndCancelMarksNothing() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        try model.perform(.markResolved, on: [row("c.txt", in: model)])
        await model.waitUntilIdle()
        #expect(model.markResolvedQuestion == GitMarkResolvedQuestion(
            paths: [GitRepositoryPath("c.txt")],
            remaining: 1
        ))
        #expect(await fixture.index.calls.isEmpty)
        model.cancelMarkResolved()
        await model.waitUntilIdle()
        #expect(model.markResolvedQuestion == nil)
        #expect(await fixture.index.calls.isEmpty)
    }

    @Test func confirmingMarksTheFileAsItIs() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        try model.perform(.markResolved, on: [row("c.txt", in: model)])
        await model.waitUntilIdle()
        let question = try #require(model.markResolvedQuestion)
        model.confirmMarkResolved(question)
        await model.waitUntilIdle()
        #expect(model.markResolvedQuestion == nil)
        #expect(await fixture.index.calls == [.stage([GitRepositoryPath("c.txt")])])
    }

    @Test func aFileWithoutMarkersIsMarkedAtOnce() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        try model.perform(.markResolved, on: [row("d.txt", in: model)])
        await model.waitUntilIdle()
        #expect(model.markResolvedQuestion == nil)
        #expect(await fixture.index.calls == [.stage([GitRepositoryPath("d.txt")])])
    }

    /// The diff header's chip goes through the same rule.
    @Test func theChipAsksTheSameWay() async {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        model.perform(.markResolved, on: GitRepositoryPath("c.txt"))
        await model.waitUntilIdle()
        #expect(model.markResolvedQuestion?.remaining == 1)
        #expect(await fixture.index.calls.isEmpty)
    }
}
