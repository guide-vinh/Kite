import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// One workspace per project window: de-duplication by canonical URL, per-window teardown, the persisted list of
/// open projects and app termination.
@MainActor
struct WorkspaceRegistryTests {
    private let fixture = WorkspaceFixture()
    private let loader: ShellEnvironmentLoader
    private let projectA = Project(url: URL(filePath: "/projects/a", directoryHint: .isDirectory))
    private let projectB = Project(url: URL(filePath: "/projects/b", directoryHint: .isDirectory))

    init() {
        loader = ShellEnvironmentLoader(provider: fixture.provider)
    }

    private func makeRegistry() -> WorkspaceRegistry {
        let fixture = fixture
        let loader = loader
        return WorkspaceRegistry(
            store: fixture.store,
            logger: Logger(subsystem: "kite.tests", category: "WorkspaceRegistryTests")
        ) { project in
            fixture.makeWorkspace(project: project.url, loader: loader)
        }
    }

    /// Opens `project` and its first terminal tab; returns the workspace and that tab's fake session.
    private func openWithTerminal(
        _ project: Project,
        in registry: WorkspaceRegistry
    ) async throws -> (WorkspaceViewModel, FakeTerminalSession) {
        let workspace = registry.workspace(for: project)
        await workspace.terminal.activate()
        let session = try #require(workspace.terminal.tabs.first?.session as? FakeTerminalSession)
        return (workspace, session)
    }

    /// HUBICON: after the hub folder changed, the tile follows the new hub while the old one's session still runs.
    @Test func theCoordinatorTileFollowsTheGivenHubOnly() async throws {
        await loader.load()
        let registry = makeRegistry()
        let (old, _) = try await openWithTerminal(projectA, in: registry)
        let tab = try #require(old.terminal.tabs.first)
        tab.claudeSessionName = CoordinatorHub.sessionName
        old.terminal.noteForegroundActivity([
            TerminalBusyTab(tabID: tab.id, title: "", processNames: ["claude"], includesClaude: true),
        ])
        #expect(registry.coordinatorTileState(ofHub: projectA.url) == .running)
        #expect(registry.coordinatorTileState(ofHub: projectB.url) == .none, "not open")
        let (new, _) = try await openWithTerminal(projectB, in: registry)
        #expect(registry.coordinatorTileState(ofHub: projectB.url) == .none, "no session yet")
        #expect(registry.openWorkspace(ofHub: projectB.url) === new)
    }

    @Test func sameURLTwiceReturnsTheSameWorkspaceWithOneEntry() {
        let registry = makeRegistry()
        let first = registry.workspace(for: projectA)
        let second = registry.workspace(for: Project(url: projectA.url))
        #expect(first === second)
        #expect(registry.openProjectURLs == [projectA.url])
        #expect(registry.existingWorkspace(for: projectA.url) === first)
        #expect(fixture.store.value(for: AppSettings.openProjects) == [projectA.url])
    }

    @Test func twoURLsGetIndependentWorkspaces() {
        let registry = makeRegistry()
        let workspaceA = registry.workspace(for: projectA)
        let workspaceB = registry.workspace(for: projectB)
        #expect(workspaceA !== workspaceB)
        #expect(workspaceA.tree !== workspaceB.tree)
        #expect(workspaceA.terminal !== workspaceB.terminal)
        #expect(workspaceA.git !== workspaceB.git)
        #expect(workspaceA.errors !== workspaceB.errors)
        #expect(workspaceA.project == projectA)
        #expect(workspaceB.project == projectB)
        #expect(registry.openProjectURLs == [projectA.url, projectB.url])
        #expect(fixture.store.value(for: AppSettings.openProjects) == [projectA.url, projectB.url])
        #expect(!registry.isEmpty)
    }

    @Test func closingAEndsOnlyItsTerminalsAndDropsItFromTheList() async throws {
        await loader.load()
        let registry = makeRegistry()
        let (workspaceA, sessionA) = try await openWithTerminal(projectA, in: registry)
        let (workspaceB, sessionB) = try await openWithTerminal(projectB, in: registry)
        #expect(sessionA !== sessionB)

        registry.close(projectA.url)
        #expect(sessionA.terminateCount == 1)
        #expect(workspaceA.terminal.tabs.isEmpty)
        #expect(sessionB.terminateCount == 0)
        #expect(workspaceB.terminal.tabs.count == 1)
        #expect(workspaceB.terminal.canCreateTab)
        #expect(registry.existingWorkspace(for: projectA.url) == nil)
        #expect(registry.openProjectURLs == [projectB.url])
        #expect(fixture.store.value(for: AppSettings.openProjects) == [projectB.url])
        #expect(!registry.showsWelcome)

        registry.close(projectB.url)
        #expect(registry.isEmpty)
        #expect(registry.showsWelcome)
        #expect(fixture.store.value(for: AppSettings.openProjects) == [])
    }

    @Test func reopeningAfterCloseBuildsANewWorkspace() {
        let registry = makeRegistry()
        let first = registry.workspace(for: projectA)
        registry.close(projectA.url)
        let second = registry.workspace(for: projectA)
        #expect(first !== second)
        #expect(registry.openProjectURLs == [projectA.url])
    }

    @Test func closingAnUnknownURLChangesNothing() {
        let registry = makeRegistry()
        _ = registry.workspace(for: projectA)
        registry.close(projectB.url)
        #expect(registry.openProjectURLs == [projectA.url])
        #expect(fixture.store.value(for: AppSettings.openProjects) == [projectA.url])
    }

    @Test func closeSavesThatWindowsLayout() {
        let registry = makeRegistry()
        let workspace = registry.workspace(for: projectA)
        workspace.layout.updateSidebarWidth(Layout.sidebarMinWidth + 1)
        fixture.store.removeAll()
        registry.close(projectA.url)
        #expect(fixture.store.value(for: AppSettings.sidebarWidth) == Layout.sidebarMinWidth + 1)
    }

    @Test func terminationEndsEverySessionAndKeepsTheList() async throws {
        await loader.load()
        let registry = makeRegistry()
        let (_, sessionA) = try await openWithTerminal(projectA, in: registry)
        let (_, sessionB) = try await openWithTerminal(projectB, in: registry)

        registry.prepareForTermination()
        #expect(sessionA.terminateCount == 1)
        #expect(sessionB.terminateCount == 1)
        #expect(registry.isTerminating)
        #expect(!registry.showsWelcome)
        #expect(fixture.store.value(for: AppSettings.openProjects) == [projectA.url, projectB.url])

        // Windows closing while the app quits must not clear the list for the next launch.
        registry.close(projectA.url)
        registry.close(projectB.url)
        #expect(fixture.store.value(for: AppSettings.openProjects) == [projectA.url, projectB.url])
        #expect(!registry.showsWelcome)
        #expect(sessionA.terminateCount == 1)

        registry.prepareForTermination() // Idempotent.
        #expect(fixture.store.value(for: AppSettings.openProjects) == [projectA.url, projectB.url])
    }

    private func owned(_ claim: WorkspaceClaim) -> WorkspaceViewModel? {
        if case let .owner(workspace) = claim {
            return workspace
        }
        return nil
    }

    /// Two windows resolving to the same canonical project (e.g. the system's window restoration and Kite's own
    /// launch restore): the first owns it, the second is told to close; the persisted list has it once.
    @Test func secondWindowForTheSameProjectIsToldToClose() throws {
        let registry = makeRegistry()
        let first = UUID()
        let second = UUID()
        let workspace = try #require(owned(registry.claimWorkspace(for: projectA, window: first)))

        let duplicate = registry.claimWorkspace(for: Project(url: projectA.url), window: second)

        #expect(owned(duplicate) == nil)
        #expect(owned(registry.claimWorkspace(for: projectA, window: first)) === workspace)
        #expect(owned(registry.claimWorkspace(for: projectB, window: second)) != nil)
        #expect(registry.openProjectURLs == [projectA.url, projectB.url])
        #expect(fixture.store.value(for: AppSettings.openProjects) == [projectA.url, projectB.url])
    }

    @Test func anotherWindowMayClaimTheProjectAfterItsWindowClosed() {
        let registry = makeRegistry()
        let first = owned(registry.claimWorkspace(for: projectA, window: UUID()))
        registry.close(projectA.url)

        let reopened = owned(registry.claimWorkspace(for: projectA, window: UUID()))

        #expect(reopened != nil)
        #expect(reopened !== first)
        #expect(registry.openProjectURLs == [projectA.url])
        #expect(fixture.store.value(for: AppSettings.openProjects) == [projectA.url])
    }
}
