import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Changes panel over recording fakes: selection, keys' actions, section links, the discard card's gate, errors and
/// the serial queue.
@MainActor
struct GitChangesViewModelTests {
    typealias Factory = GitStatusFactory
    typealias Call = FakeGitIndexService.Call

    static let changes = [
        Factory.change("s.txt", index: .modified),
        Factory.change("both.txt", index: .modified, worktree: .modified),
        Factory.change("m.txt", worktree: .modified),
        Factory.change("n.txt", worktree: .modified),
        Factory.change("u.txt", worktree: .untracked, kind: .untracked),
        Factory.change("v.txt", worktree: .untracked, kind: .untracked),
    ]

    func started(
        _ changes: [GitFileChange] = changes,
        operation: GitOperation = .none
    ) async throws -> (fixture: WorkspaceFixture, workspace: WorkspaceViewModel) {
        let status = Factory.status(changes: changes, operation: operation)
        let fixture = WorkspaceFixture(gitResult: .success(status), watcher: FakeFileWatcher(finishesAtOnce: true))
        let workspace = fixture.makeWorkspace(project: Factory.root)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        return (fixture, workspace)
    }

    func id(_ path: String, _ section: GitSectionKind) -> GitChangeRowID {
        GitChangeRowID(section: section, path: GitRepositoryPath(path))
    }

    func paths(_ names: String...) -> [GitRepositoryPath] {
        names.map(GitRepositoryPath.init)
    }

    func row(_ path: String, _ section: GitSectionKind, in model: GitChangesViewModel) throws -> GitChangeRow {
        try #require(model.presentation?.rows(in: section).first { $0.path == path })
    }

    // MARK: Badge and sections

    /// The Changes chip (what `SidebarView` passes to the navigator) and the rail tile give one number: files, so
    /// both.txt, listed in Staged and in Changes, counts once.
    @Test func theChipAndTheRailCountFiles() async throws {
        let (_, workspace) = try await started()
        guard case let .ready(presentation) = workspace.git.state else {
            Issue.record("no status shown")
            return
        }
        #expect(presentation.sections.flatMap(\.rows).count == 7, "both.txt is in Staged and in Changes")
        #expect(workspace.git.changedFileCount == 6)
        #expect(ProjectRailSnapshot(gitState: workspace.git.state).changedFileCount == 6)
    }

    @Test func staged0IsListedWhenThereAreOtherRowsAndConflictedComesFirst() {
        let status = Factory.status(changes: [
            Factory.change("m.txt", worktree: .modified), Factory.change("c.txt", kind: .unmerged),
        ])
        let kinds = GitStatusPresentation(status: status).panelSections.map(\.kind)
        #expect(kinds == [.conflicted, .staged, .unstaged])
        #expect(GitStatusPresentation(status: Factory.status()).panelSections.isEmpty, "clean: \"No changes\"")
    }

    // MARK: Selection

    @Test func oneFileCanBeSelectedInEitherSection() async throws {
        let (_, workspace) = try await started()
        let model = workspace.changes
        model.userSelected([id("both.txt", .unstaged)])
        #expect(model.selectedRows.map(\.section) == [.unstaged])
        model.userSelected([id("both.txt", .staged)])
        #expect(model.selectedRows.map(\.section) == [.staged])
    }

    @Test func aClickOpensTheDiffAndAMultiSelectionDoesNot() async throws {
        let (_, workspace) = try await started()
        let model = workspace.changes
        model.userSelected([id("m.txt", .unstaged)])
        await workspace.lastSelectTask?.value
        #expect(workspace.selection == Factory.root.appending(path: "m.txt"))
        #expect(workspace.editorTabs.activeTab?.diff?.key.path == GitRepositoryPath("m.txt"))
        #expect(workspace.editorTabs.activeTab?.isPreview == true)
        model.userSelected([id("m.txt", .unstaged), id("n.txt", .unstaged)])
        await workspace.lastSelectTask?.value
        #expect(workspace.selection == Factory.root.appending(path: "m.txt"))
        #expect(workspace.editorTabs.tabs.count == 1)
    }

    @Test func returnPinsTheDiffAndADoubleClickToo() async throws {
        let (_, workspace) = try await started()
        let model = workspace.changes
        model.userSelected([id("m.txt", .unstaged)])
        model.openSelection()
        await workspace.lastSelectTask?.value
        #expect(workspace.editorTabs.tabs.count == 1)
        #expect(workspace.editorTabs.activeTab?.isPreview == false)
    }

    @Test func selectAllTakesTheSectionOfTheLastRow() async throws {
        let (_, workspace) = try await started()
        let model = workspace.changes
        model.userSelected([id("u.txt", .untracked)])
        model.selectSection()
        #expect(model.selection == [id("u.txt", .untracked), id("v.txt", .untracked)])
    }

    @Test func theListFollowsAnActivatedTabAndKeepsAMultiSelection() async throws {
        let (_, workspace) = try await started()
        let model = workspace.changes
        model.follow(Factory.root.appending(path: "n.txt"))
        #expect(model.selection == [id("n.txt", .unstaged)])
        model.userSelected([id("m.txt", .unstaged), id("n.txt", .unstaged)])
        model.follow(Factory.root.appending(path: "n.txt"))
        #expect(model.selection.count == 2)
        model.follow(Factory.root.appending(path: "elsewhere.txt"))
        #expect(model.selection.isEmpty)
    }

    @Test func aStagedRowHandsTheSelectionToItsNeighbour() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        model.userSelected([id("m.txt", .unstaged)])
        let after = Self.changes.map { $0.path == "m.txt" ? Factory.change("m.txt", index: .modified) : $0 }
        await fixture.git.setResult(.success(Factory.status(changes: after)))
        workspace.git.requestRefresh()
        await workspace.git.waitUntilIdle()
        #expect(model.selection == [id("n.txt", .unstaged)])
    }

    // MARK: Actions

    @Test func spaceStagesAndUnstagesAndLeavesConflictsAlone() async throws {
        let conflicted = Factory.change("c.txt", kind: .unmerged)
        let (fixture, workspace) = try await started(Self.changes + [conflicted])
        let model = workspace.changes
        model.userSelected([
            id("m.txt", .unstaged),
            id("s.txt", .staged),
            id("c.txt", .conflicted),
            id("u.txt", .untracked),
        ])
        model.toggleSelection()
        await model.waitUntilIdle()
        #expect(await fixture.index.calls == [.stage(paths("m.txt", "u.txt")), .unstage(paths("s.txt"))])
    }

    @Test func sectionLinksActOnTheirSectionOnly() async throws {
        let (fixture, workspace) = try await started()
        let model = workspace.changes
        model.performSectionLink(of: .unstaged)
        model.performSectionLink(of: .untracked)
        model.performSectionLink(of: .staged)
        await model.waitUntilIdle()
        #expect(await fixture.index.calls == [
            .stage(paths("both.txt", "m.txt", "n.txt")), .stage(paths("u.txt", "v.txt")),
            .unstage(paths("s.txt", "both.txt")),
        ])
    }

    @Test func markResolvedStagesThatFileOnly() async throws {
        let conflicted = [Factory.change("c.txt", kind: .unmerged), Factory.change("d.txt", kind: .unmerged)]
        let (fixture, workspace) = try await started(conflicted)
        let model = workspace.changes
        try model.perform(.markResolved, on: [row("c.txt", .conflicted, in: model)])
        await model.waitUntilIdle()
        #expect(await fixture.index.calls == [.stage(paths("c.txt"))])
    }

    @Test func theContextMenuActsOnTheSelectionItBelongsTo() async throws {
        let (_, workspace) = try await started()
        let model = workspace.changes
        model.userSelected([id("m.txt", .unstaged), id("n.txt", .unstaged)])
        #expect(try model.targets(for: row("m.txt", .unstaged, in: model)).count == 2)
        #expect(try model.targets(for: row("u.txt", .untracked, in: model)).map(\.path) == ["u.txt"])
    }

    @Test func nothingToDoDisablesTheMenuActions() async throws {
        let (fixture, workspace) = try await started([Factory.change("c.txt", kind: .unmerged)])
        let model = workspace.changes
        #expect(!model.canStageAll)
        #expect(!model.canUnstageAll)
        model.stageAll()
        model.unstageAll()
        await model.waitUntilIdle()
        #expect(await fixture.index.calls.isEmpty)
    }
}
