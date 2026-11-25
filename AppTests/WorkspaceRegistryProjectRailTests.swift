import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// `WorkspaceRegistry` as the rail's source: reordering (persisted), the git snapshot and the terminal activities of
/// real workspaces over fake sessions.
@MainActor
struct WorkspaceRegistryProjectRailTests {
    private let fixture = WorkspaceFixture()
    private let loader: ShellEnvironmentLoader
    private let projects = ["a", "b", "c"].map { Project(url: URL(
        filePath: "/projects/\($0)",
        directoryHint: .isDirectory
    )) }

    init() {
        loader = ShellEnvironmentLoader(provider: fixture.provider)
    }

    private func makeRegistry() -> WorkspaceRegistry {
        let fixture = fixture
        let loader = loader
        let registry = WorkspaceRegistry(
            store: fixture.store,
            logger: Logger(subsystem: "kite.tests", category: "WorkspaceRegistryProjectRailTests")
        ) { project in
            fixture.makeWorkspace(project: project.url, loader: loader)
        }
        for project in projects {
            _ = registry.workspace(for: project)
        }
        return registry
    }

    private var urls: [URL] {
        projects.map(\.url)
    }

    @Test func moveProjectReordersAndPersists() {
        let registry = makeRegistry()
        registry.moveProject(urls[0], by: 1)
        #expect(registry.openProjectURLs == [urls[1], urls[0], urls[2]])
        #expect(fixture.store.value(for: AppSettings.openProjects) == [urls[1], urls[0], urls[2]])
        registry.moveProject(urls[2], by: -2)
        #expect(registry.openProjectURLs == [urls[2], urls[1], urls[0]])
        #expect(fixture.store.value(for: AppSettings.openProjects) == [urls[2], urls[1], urls[0]])
    }

    /// VoiceOver's Move Up / Move Down (brief 28b) and a drop reach the registry and persist the order.
    @Test func railMovesPersistThroughTheRegistry() {
        let registry = makeRegistry()
        let announcer = FakeProjectRailAnnouncer()
        let rail = ProjectRailViewModel(
            source: registry, switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: FakeSettingsStore(),
            announcer: announcer, logger: Logger(subsystem: "kite.tests", category: "WorkspaceRegistryProjectRailTests")
        )
        rail.accessibilityMove(urls[0], by: 1, in: registry.openProjectURLs.map { [$0] })
        #expect(fixture.store.value(for: AppSettings.openProjects) == [urls[1], urls[0], urls[2]])
        rail.accessibilityMove(urls[2], by: -1, in: registry.openProjectURLs.map { [$0] })
        #expect(fixture.store.value(for: AppSettings.openProjects) == [urls[1], urls[2], urls[0]])
        #expect(announcer.announcements.count == 2)
        rail.beginDrag(urls[0])
        rail.dropDragged(atSlot: 0, payload: ProjectAvatarColor.pathKey(of: urls[0]))
        #expect(registry.openProjectURLs == [urls[0], urls[1], urls[2]])
        #expect(fixture.store.value(for: AppSettings.openProjects) == urls)
    }

    @Test func moveProjectPastTheEndsOrUnknownDoesNothing() {
        let registry = makeRegistry()
        registry.moveProject(urls[0], by: -1)
        registry.moveProject(urls[2], by: 1)
        registry.moveProject(urls[1], by: 0)
        registry.moveProject(URL(filePath: "/projects/closed", directoryHint: .isDirectory), by: 1)
        #expect(registry.openProjectURLs == urls)
        #expect(fixture.store.value(for: AppSettings.openProjects) == urls)
    }

    @Test func snapshotIsNilForAClosedProject() {
        let registry = makeRegistry()
        #expect(registry.railSnapshot(for: urls[0]) == ProjectRailSnapshot(branch: nil, changedFileCount: 0))
        registry.close(urls[0])
        #expect(registry.railSnapshot(for: urls[0]) == nil)
    }

    @Test func terminalActivitiesReportBusySessionsOnly() async throws {
        let registry = makeRegistry()
        let workspace = try #require(registry.existingWorkspace(for: urls[0]))
        await loader.load()
        await workspace.terminal.activate()
        workspace.terminal.newTab()
        let sessions = fixture.sessionProvider.sessions
        #expect(sessions.count == 2)
        #expect(await registry.terminalActivities(for: urls[0]).isEmpty) // Both idle.
        sessions[1].foregroundActivityResult = .running(processNames: ["claude"])
        let activities = await registry.terminalActivities(for: urls[0])
        #expect(activities == [.running(processNames: ["claude"])])
        #expect(ProjectTerminalStatus(activities: activities).claude == .running)
        #expect(await registry.terminalActivities(for: urls[1]).isEmpty)
        #expect(await registry.terminalActivities(for: URL(filePath: "/nope", directoryHint: .isDirectory)).isEmpty)
    }

    /// The path-based Claude flag (native installer: named by its version) reaches the rail's status.
    @Test func terminalActivitiesCarryTheClaudeFlag() async throws {
        let registry = makeRegistry()
        let workspace = try #require(registry.existingWorkspace(for: urls[0]))
        await loader.load()
        await workspace.terminal.activate()
        let session = try #require(fixture.sessionProvider.sessions.first)
        session.foregroundActivityResult = .running(processNames: ["2.1.3"], includesClaude: true)
        let activities = await registry.terminalActivities(for: urls[0])
        #expect(activities == [.running(processNames: ["2.1.3"], includesClaude: true)])
        #expect(ProjectTerminalStatus(activities: activities).claude == .running)
    }
}
