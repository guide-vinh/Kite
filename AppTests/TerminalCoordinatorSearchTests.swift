import CoreKit
import Foundation
@testable import Kite
import Testing

/// HUBICON: a coordinator trigger shows the Claude Code session that already runs in the hub folder, whoever
/// started it, before it types or opens anything (`TerminalTabsViewModel+CoordinatorSearch`).
@MainActor
struct TerminalCoordinatorSearchTests {
    static let line = "claude --name agent-tong --add-dir /projects/app"
    static let claude = TerminalForegroundActivity.running(processNames: ["claude"], includesClaude: true)
    static let codex = TerminalForegroundActivity.running(processNames: ["codex"], includesCodex: true)
    let fixture = TerminalTestFixture()

    /// The panel with `count` tabs, every shell idle in the hub folder, the last one selected.
    private func panel(tabs count: Int) async throws -> (TerminalTabsViewModel, [FakeTerminalSession]) {
        let viewModel = await fixture.makeActivatedViewModel()
        while viewModel.tabs.count < count {
            _ = try #require(viewModel.openTab(workingDirectory: nil, startupCommand: nil))
        }
        let sessions = try viewModel.tabs.map { try #require(fixture.session(of: $0)) }
        for session in sessions {
            session.shellWorkingDirectoryResult = fixture.projectRoot
        }
        viewModel.select(id: viewModel.tabs[count - 1].id)
        return (viewModel, sessions)
    }

    private func typedNothing(_ sessions: [FakeTerminalSession]) -> Bool {
        sessions.allSatisfy { $0.typedLines.isEmpty && $0.insertedTexts.isEmpty }
    }

    @Test func aSessionStartedByHandIsShownAndNothingIsStarted() async throws {
        let (viewModel, sessions) = try await panel(tabs: 3)
        sessions[0].foregroundActivityResult = Self.claude
        var shown = 0
        viewModel.onUserOpenedTab = { shown += 1 }
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.tabs.count == 3)
        #expect(viewModel.selectedTabID == viewModel.tabs[0].id)
        #expect(viewModel.coordinatorTab === viewModel.tabs[0])
        #expect(viewModel.tabs[0].claudeSessionName == nil, "it does not run under the coordinator's name")
        #expect(shown == 1, "the panel is shown")
        #expect(typedNothing(sessions))
    }

    @Test func aSecondPressStaysOnThatSession() async throws {
        let (viewModel, sessions) = try await panel(tabs: 2)
        sessions[0].foregroundActivityResult = Self.claude
        await viewModel.startCoordinatorSession(line: Self.line)
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.tabs.count == 2)
        #expect(typedNothing(sessions))
    }

    @Test func twoPressesAtOnceOpenOneSession() async throws {
        let (viewModel, _) = try await panel(tabs: 2)
        async let first: Void = viewModel.startCoordinatorSession(line: Self.line)
        async let second: Void = viewModel.startCoordinatorSession(line: Self.line)
        _ = await (first, second)
        #expect(viewModel.tabs.count == 3)
    }

    @Test func theCoordinatorsOwnRunningTabComesFirst() async throws {
        let (viewModel, sessions) = try await panel(tabs: 2)
        viewModel.tabs[0].claudeSessionName = CoordinatorHub.sessionName
        sessions[0].foregroundActivityResult = Self.claude
        sessions[1].foregroundActivityResult = Self.claude
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.selectedTabID == viewModel.tabs[0].id)
        #expect(viewModel.adoptedCoordinatorTabID == nil)
    }

    @Test(arguments: [TerminalForegroundActivity.idle, .running(processNames: ["vim"])])
    func aRunningSessionComesBeforeTheCoordinatorsTabWithoutOne(activity: TerminalForegroundActivity) async throws {
        let (viewModel, sessions) = try await panel(tabs: 2)
        viewModel.tabs[1].claudeSessionName = CoordinatorHub.sessionName
        sessions[1].foregroundActivityResult = activity
        sessions[0].foregroundActivityResult = Self.claude
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.coordinatorTab === viewModel.tabs[0], "the one coordinator tab")
        #expect(viewModel.selectedTabID == viewModel.tabs[0].id)
        #expect(typedNothing(sessions))
    }

    @Test func ofSeveralTheSelectedOneWins() async throws {
        let (viewModel, sessions) = try await panel(tabs: 3)
        sessions.forEach { $0.foregroundActivityResult = Self.claude }
        viewModel.select(id: viewModel.tabs[1].id)
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.coordinatorTab === viewModel.tabs[1])
    }

    @Test func elseTheMostRecentlyUsedOne() async throws {
        let (viewModel, sessions) = try await panel(tabs: 4)
        sessions.prefix(3).forEach { $0.foregroundActivityResult = Self.claude }
        for index in [0, 2, 1, 3] {
            viewModel.select(id: viewModel.tabs[index].id)
        }
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.coordinatorTab === viewModel.tabs[1])
    }

    @Test func aSubfolderAnUnreadableFolderAndCodexDoNotCount() async throws {
        let (viewModel, sessions) = try await panel(tabs: 3)
        sessions[0].foregroundActivityResult = Self.claude
        sessions[0].shellWorkingDirectoryResult = fixture.projectRoot.appending(path: "handoffs")
        sessions[1].foregroundActivityResult = Self.claude
        sessions[1].shellWorkingDirectoryResult = nil
        sessions[2].foregroundActivityResult = Self.codex
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.tabs.count == 4)
        #expect(fixture.session(of: viewModel.selectedTab)?.configuration?.startupCommand == Self.line)
        #expect(typedNothing(sessions))
    }

    @Test func aTabThatClosesDuringTheProbeIsNotTaken() async throws {
        let (viewModel, sessions) = try await panel(tabs: 2)
        let id = viewModel.tabs[0].id
        sessions[0].foregroundActivityResult = Self.claude
        sessions[0].onForegroundProbe = { viewModel.closeTab(id: id) }
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.adoptedCoordinatorTabID == nil)
        #expect(viewModel.tabs.count == 2, "a new one opened instead of the closed one")
        #expect(viewModel.coordinatorTab === viewModel.selectedTab)
    }

    @Test func aSessionThatEndsRightAfterTheProbeGetsNothingTypedUntilTheNextPress() async throws {
        let (viewModel, sessions) = try await panel(tabs: 2)
        sessions[0].foregroundActivityResult = Self.claude
        sessions[0].onForegroundProbe = { sessions[0].foregroundActivityResult = .idle }
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.selectedTabID == viewModel.tabs[0].id)
        #expect(typedNothing(sessions))
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(sessions[0].typedLines == [Self.line])
        #expect(viewModel.tabs[0].claudeSessionName == CoordinatorHub.sessionName, "now it runs under that name")
        #expect(viewModel.tabs.count == 2)
    }

    @Test func aPickedTabUsedForAnotherFolderIsLeftAlone() async throws {
        let (viewModel, sessions) = try await panel(tabs: 2)
        sessions[0].foregroundActivityResult = Self.claude
        await viewModel.startCoordinatorSession(line: Self.line)
        sessions[0].shellWorkingDirectoryResult = URL(filePath: "/projects/other")
        #expect(await !viewModel.typeCoordinatorPointer("pointer"))
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.tabs.count == 3)
        #expect(viewModel.coordinatorTab === viewModel.tabs[2])
        #expect(typedNothing(sessions))
    }

    @Test func sendToCoordinatorTypesInThePickedTab() async throws {
        let (viewModel, sessions) = try await panel(tabs: 2)
        viewModel.tabs[1].claudeSessionName = CoordinatorHub.sessionName // An earlier hub tab, idle now.
        sessions[0].foregroundActivityResult = Self.claude
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(await viewModel.typeCoordinatorPointer("pointer"))
        #expect(sessions[0].insertedTexts == ["pointer"])
        #expect(sessions[1].insertedTexts.isEmpty)
        #expect(viewModel.coordinatorTileState != nil)
    }

    @Test func closingThePickedTabLeavesNoMark() async throws {
        let (viewModel, sessions) = try await panel(tabs: 2)
        sessions[0].foregroundActivityResult = Self.claude
        await viewModel.startCoordinatorSession(line: Self.line)
        viewModel.closeTab(id: viewModel.tabs[0].id)
        #expect(viewModel.coordinatorTab == nil)
    }

    @Test func aLinkToTheHubIsTheHub() async throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appending(path: "kite-tests-\(UUID().uuidString)")
        defer { try? files.removeItem(at: folder) } // Cleanup of a temporary folder.
        let hub = folder.appending(path: "hub", directoryHint: .isDirectory)
        try files.createDirectory(at: hub, withIntermediateDirectories: true)
        let link = folder.appending(path: "link")
        try files.createSymbolicLink(at: link, withDestinationURL: hub)
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(projectRoot: hub)
        await viewModel.activate()
        let session = try #require(fixture.session(of: viewModel.tabs.first))
        session.foregroundActivityResult = Self.claude
        session.shellWorkingDirectoryResult = link
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.tabs.count == 1)
        #expect(viewModel.coordinatorTab === viewModel.tabs[0])
    }

    @Test func foldersCompareWithoutTheSlashAndTheUnicodeForm() {
        let composed = URL(filePath: "/hubs/\u{1EC7}", directoryHint: .notDirectory)
        let decomposed = URL(filePath: "/hubs/e\u{323}\u{302}/", directoryHint: .isDirectory)
        #expect(CoordinatorHub.isSameFolder(composed, decomposed))
        #expect(!CoordinatorHub.isSameFolder(composed, URL(filePath: "/hubs")))
    }

    @Test func aRelaunchKeepsThePickedTabAsTheCoordinators() async throws {
        await fixture.loader.load()
        let first = fixture.makeViewModel(memory: fixture.memory())
        await first.activate()
        _ = try #require(first.openTab(workingDirectory: nil, startupCommand: nil))
        let session = try #require(fixture.session(of: first.tabs[0]))
        session.shellWorkingDirectoryResult = fixture.projectRoot
        session.foregroundActivityResult = Self.claude
        await first.startCoordinatorSession(line: Self.line)
        first.terminateAll()

        let second = fixture.makeViewModel(memory: fixture.memory())
        await second.activate()
        #expect(second.tabs.count == 2)
        #expect(second.coordinatorTab === second.tabs[0])
        #expect(second.tabs[0].claudeSessionName == nil)
        await second.startCoordinatorSession(line: Self.line)
        #expect(fixture.session(of: second.tabs[0])?.typedLines == [Self.line], "its shell is fresh and idle")
        #expect(second.tabs.count == 2)
        second.terminateAll()
    }
}
