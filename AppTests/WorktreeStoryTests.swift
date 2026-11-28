import CoreKit
import FileSystemKit
import Foundation
@testable import Kite
import os
import Testing

/// G5's story against real git in a temp sandbox, through the composition root's own wiring
/// (`AppEnvironment.worktreeActions`): New AI Session in New Worktree… → the worktree folder exists → its project is
/// opened → an AI tab starts there (a scripted tool check, as the AI session tests do) → Remove Worktree… on the clean
/// worktree → the folder is gone and the branch is kept.
@MainActor
@Suite(.serialized)
struct WorktreeStoryTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    private struct Story {
        let repository: TemporaryGitRepository
        let store = FakeSettingsStore()
        let loader: ShellEnvironmentLoader
        let picker: ProjectPickerViewModel
        let registry: WorkspaceRegistry
        let windows: ProjectWindowsModel
        let actions: WorktreeActions
        let presenter = FakeProjectPresenter()
    }

    private func story() async throws -> Story {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory, nested: true)
        try repository.write("README.md")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "first"])
        let store = FakeSettingsStore()
        let loader = ShellEnvironmentLoader(provider: FakeShellEnvironmentProvider(environment: repository.environment))
        await loader.load()
        let services = LiveWorkspace.services(
            store: store, loggerFactory: loggerFactory, watcher: FakeFileWatcher(),
            files: FileManagerFileOperator(loggerFactory: loggerFactory)
        )
        let fixture = WorkspaceFixture()
        let picker = ProjectPickerViewModel(
            store: store, picker: FakeFolderPicker(), validator: FileManagerFolderValidator(), appName: "Kite",
            logger: WorkspaceFixture.logger, restoresOpenProjects: false
        )
        let registry = WorkspaceRegistry(store: store, logger: WorkspaceFixture.logger) {
            fixture.makeWorkspace(project: $0.url, loader: loader)
        }
        let windows = ProjectWindowsModel(store: store, logger: WorkspaceFixture.logger, loadRestorable: { [] })
        let router = ProjectWindowRouter(windows: windows, settings: store) { _ in }
        let coordinator = ProjectWindowCoordinator(
            windows: windows, workspaces: registry, fronting: FakeProjectWindowSwitcher()
        )
        let actions = AppEnvironment.worktreeActions(.init(
            loader: loader, services: services, picker: picker, registry: registry, windows: windows,
            router: router, windowCoordinator: coordinator, logger: WorkspaceFixture.logger
        ))
        return Story(
            repository: repository, loader: loader, picker: picker, registry: registry, windows: windows,
            actions: actions
        )
    }

    @Test func newSessionInANewWorktreeThenRemoveIt() async throws {
        let story = try await story()
        defer { story.repository.remove() }
        let main = story.registry.workspace(for: Project(url: story.repository.root))
        #expect(await waitUntil { story.actions.facts.fact(for: story.repository.root)?.kind == .main })
        #expect(story.actions.newSessionUnavailableReason(main) == nil)
        #expect(story.actions.removalUnavailableReason(story.repository.root) == .mainWorktree)

        await story.actions.newSession(in: main, presenter: story.presenter)
        let prompt = try #require(story.actions.launcher.prompt)
        #expect(prompt.name == "ai-session-1")
        await prompt.create()
        let failure = prompt.failure?.localizedDescription ?? ""
        #expect(await waitUntil { story.presenter.presented.count == 1 }, "\(failure)")
        let worktree = try #require(story.presenter.presented.first)
        #expect(worktree.lastPathComponent == "ai-session-1")
        #expect(worktree.deletingLastPathComponent().lastPathComponent == "project-worktrees")
        let readme = worktree.appending(path: "README.md").path(percentEncoded: false)
        #expect(FileManager.default.fileExists(atPath: readme), "the worktree has the files")

        // The router would show it in a window, whose view makes the workspace: the pending AI tab starts there.
        let opened = story.registry.workspace(for: Project(url: worktree))
        #expect(await waitUntil {
            opened.terminal.tabs.contains { $0.claudeSessionName == "ai-session-1" }
        }, "the AI tab started in the worktree's project, Claude Code named after its folder")
        #expect(await waitUntil { story.actions.facts.fact(for: worktree)?.isLinked == true })
        #expect(story.actions.facts.fact(for: worktree)?.branch == "ai-session-1")
        #expect(story.actions.removalUnavailableReason(worktree) == nil)

        await story.actions.remove(worktree, origin: worktree)
        let confirm = try #require(story.actions.removal.prompt)
        guard case .confirm = confirm.step else {
            Issue.record("a clean worktree asks once: \(confirm.step)")
            return
        }
        await story.actions.removal.confirm(confirm)
        #expect(story.registry.existingWorkspace(for: worktree) == nil, "its project closed first")
        #expect(!FileManager.default.fileExists(atPath: worktree.path(percentEncoded: false)), "the folder is gone")
        let branches = try await story.repository.output(["branch", "--list", "--format=%(refname:short)"])
        #expect(branches.split(separator: "\n").contains("ai-session-1"), "the branch is kept")
        #expect(story.actions.facts.fact(for: worktree) == nil, "the removed worktree's fact is gone")
        story.registry.close(story.repository.root)
    }
}
